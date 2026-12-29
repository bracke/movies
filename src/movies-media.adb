with Ada.Directories;
with Movies.Local_Path;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Hostkit.Regular_Files;
with Hostkit.Fs;
with Movies.History;
with Interfaces;
with Videolib.Metadata;
with Videolib.Playback;
with Videolib.Filters;
with Videolib.Seeking;
with Videolib.Readers;
with Videolib.Thumbnails;
with Videolib.Tracks;

package body Movies.Media is
   use Videolib;
   use type GNAT.OS_Lib.File_Descriptor;

   function Budget (Prefs : Settings.Values) return Limits.Limit_Set is
     (Bounds with delta
        Max_Frame_Pixels => Positive_64 (Settings.Get (Prefs, Settings.Frame_Mib) * 1_048_576),
        Max_Output_Queue_Frames => Settings.Get (Prefs, Settings.Queue_Frames),
        Max_Subtitle_Bytes => Byte_Count (Settings.Get (Prefs, Settings.Subtitle_Kib) * 1_024));

   procedure Present (Frame : Frames.Frame; Result : out Picture; Status : out Status_Code) is
      W, H : Natural;
      Report : Rendering.Render_Report;
      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
         --  Both APIs use packed octets. This constrained view aliases only the
         --  fresh destination for the synchronous duration of Render_To.
         pragma Compile_Time_Error
           (Guikit.Shared_Bytes.Byte_Buffer'Component_Size /= Byte_Array'Component_Size
            or else Byte_Array'Alignment > Guikit.Shared_Bytes.Byte_Buffer'Alignment, "incompatible pixel layout");
         Target : Byte_Array (1 .. Byte_Offset (Data'Length)) with Import, Address => Data'Address;
      begin
         Rendering.Render_To (Frame, Target, Byte_Count (W) * 4, Report, Status, Options, Bounds);
      end Fill;
   begin
      Result := (others => <>);
      Rendering.Output_Size (Frame.Info, Options, W, H, Status);
      if Status /= Ok then
         return;
      elsif W not in 1 .. Options.Width or else H not in 1 .. Options.Height
        or else W > 8_388_608 / H
      then
         Status := Over_Limit;
         return;
      end if;
      Result.Pixels := Guikit.Shared_Bytes.Create (4 * W * H, Fill'Access);
      if Status = Ok then
         Result.Width := W;
         Result.Height := H;
      else
         Result := (others => <>);
      end if;
   end Present;

   function Regular (Path : String) return Boolean is
      Supported : Boolean;
      File : GNAT.OS_Lib.File_Descriptor;
   begin
      if not Movies.Local_Path (Path) then
         return False;
      end if;
      File := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      if File = GNAT.OS_Lib.Invalid_FD then
         return False;
      end if;
      GNAT.OS_Lib.Close (File);
      return Supported;
   end Regular;

   procedure Prepare
     (Path : String; S : out Commands.Snapshot; Track : out Track_Id; Image : out Imagelib.Image;
      Token : Limits.Cancellation_Token := Limits.No_Token;
      Budget_Set : Limits.Limit_Set := Bounds)
   is
      use type Tracks.Track_Kind;
      Input : Readers.Reader;
      Report : Thumbnails.Thumbnail_Report;
      function Measurement (Value : Natural) return String is (if Value = 0 then " ?" else Value'Image);
      procedure Add (List : in out Commands.Selection; Info : Tracks.Track_Info) is
      begin
         List.Count := List.Count + 1;
         List.Tracks (List.Count) := Info.Id;
         List.Languages (List.Count) := Settings.Identify (To_String (Info.Language));
         if Info.Default and List.Preferred = 0 then
            List.Preferred := List.Count;
         end if;
      end Add;
   begin
      S := (State => Commands.Failed, Error => Unreadable, others => <>);
      Track := No_Track;
      if not Regular (Path) then
         return;
      end if;
      Readers.Open_File (Input, Path, (Token => Token, others => <>), Budget_Set, S.Error);
      if S.Error /= Ok then
         return;
      end if;
      declare
         Info : constant Metadata.Media_Info := Readers.Inspect (Input);
      begin
         S.Title := To_Unbounded_String (Ada.Directories.Simple_Name (Path));
         S.Length := Info.Duration;
         S.Size_Known := Info.Size_Known;
         S.Source_Bytes := Info.Size;
         S.Seekable := Readers.Can_Seek (Input);
         S.Details := To_Unbounded_String (Info.Container'Image);
         for I in 1 .. Info.Diagnostics.Count loop
            declare
               D renames Info.Diagnostics.Items (I);
            begin
               Append (S.Details, ASCII.LF & D.Severity'Image & " " & D.Code'Image &
                       (if D.Track /= No_Track then " #" & D.Track'Image else "") &
                       (if D.Offset_Known then " @" & D.Offset'Image else ""));
            end;
         end loop;
         if Info.Diagnostics.Dropped > 0 then
            Append (S.Details, ASCII.LF & "+" & Info.Diagnostics.Dropped'Image);
         end if;
         for Chapter of Info.Chapters loop
            Commands.Add_Chapter (S, Chapter.Start);
         end loop;
         for T of Info.Tracks loop
            if T.Enabled and not T.Encrypted and T.Support = Ok then
               if T.Kind = Tracks.Video_Track and S.Video.Count < S.Video.Tracks'Last then
                  Add (S.Video, T);
                  if T.Id = Readers.Selected_Video (Input) then
                     S.Video.Current := S.Video.Count;
                  end if;
               elsif T.Kind = Tracks.Audio_Track and S.Audio.Count < S.Audio.Tracks'Last then
                  Add (S.Audio, T);
                  S.Audio.Current := 1;
               end if;
            end if;
            Append (S.Details, ASCII.LF & "#" & T.Id'Image & " " & T.Kind'Image & "  " & T.Codec'Image);
            if T.Codec in AVC | HEVC | VP8 | VP9 | AV1 | AAC then
               declare
                  Profile : constant String := Tracks.Profile (T);
               begin
                  Append (S.Details, ASCII.LF & "PROFILE " & (if Profile = "" then "?" else Profile));
               end;
            end if;
            if not T.Enabled then
               Append (S.Details, " DISABLED");
            end if;
            if T.Kind = Tracks.Video_Track then
               Append (S.Details, ASCII.LF & Measurement (T.Video.Coded_Width) & " x" &
                       Measurement (T.Video.Coded_Height) &
                       "  SAR" & T.Video.Sample_Aspect.Numerator'Image & "/" & T.Video.Sample_Aspect.Denominator'Image);
               if T.Video.Rate_Known then
                  Append (S.Details, T.Video.Frame_Rate.Numerator'Image & "/" &
                          T.Video.Frame_Rate.Denominator'Image & " fps");
               else
                  Append (S.Details, " ? fps");
               end if;
               if T.Video.Display_Known then
                  Append (S.Details, ASCII.LF & T.Video.Display_Width'Image & " x" & T.Video.Display_Height'Image);
               else
                  Append (S.Details, ASCII.LF & "? x ?");
               end if;
               Append (S.Details, ASCII.LF & T.Video.Display'Image & " " & T.Video.Scan'Image &
                       Measurement (T.Video.Bit_Depth) & " bpc" & ASCII.LF & T.Video.Colour.Matrix'Image & " " &
                       T.Video.Colour.Sample_Range'Image & ASCII.LF & T.Video.Colour.Primaries'Image & " " &
                       T.Video.Colour.Transfer'Image);
            elsif T.Kind = Tracks.Audio_Track then
               S.Has_Audio := True;
               Append (S.Details, (if T.Audio.Rate_Known then T.Audio.Sample_Rate'Image else " ?") & " Hz /" &
                       (if T.Audio.Channels_Known then T.Audio.Channels'Image else " ?") & " ch" &
                       (if T.Audio.Bits_Known then T.Audio.Bits_Per_Sample'Image else " ?") & " bit");
            elsif T.Kind = Tracks.Subtitle_Track and T.Subtitle.Text and not T.Encrypted and T.Support = Ok
              and T.Enabled and S.Text_Tracks.Count < S.Text_Tracks.Tracks'Last
            then
               Add (S.Text_Tracks, T);
               if Track = No_Track then
                  Track := T.Id;
                  S.Has_Text := True;
                  S.Text_Tracks.Current := 1;
               end if;
            end if;
            if Length (T.Language) in 1 .. 64 and then (for all C of To_String (T.Language) => C in '!' .. '~') then
               Append (S.Details, " " & To_String (T.Language));
            end if;
            if T.Encrypted then
               Append (S.Details, " PROTECTED_CONTENT");
            elsif T.Support /= Ok then
               Append (S.Details, " " & T.Support'Image);
            end if;
         end loop;
      end;
      Readers.Close (Input);
      Thumbnails.Extract_File (Path, (Render => Options, others => <>), Image, Report, S.Error, Budget_Set, Token);
      if S.Error = Ok then
         S.Position := Report.Actual;
         S.State := Commands.Ready;
         S.Has_Frame := True;
      end if;
   end Prepare;

   procedure Step
     (Path : String; Current : Tick; Forward : Boolean; Actual : out Commands.Time;
      Image : out Imagelib.Image; Status : out Status_Code; Budget_Set : Limits.Limit_Set := Bounds)
   is
      Navigator : Videolib.Playback.Session;
      Frame : Frames.Frame;
      Report : Rendering.Render_Report;
   begin
      Actual := (others => <>);
      if not Regular (Path) then
         Status := Unreadable;
         return;
      end if;
      Videolib.Playback.Open_File
        (Navigator, Path, Status, (Filters => Filters.Deinterlaced, others => <>), Budget_Set);
      if Status = Ok then
         Videolib.Playback.Seek (Navigator, Current, Readers.Nearest_Frame, Frame, Status);
      end if;
      if Status = Ok then
         if Forward then
            Videolib.Playback.Step_Forward (Navigator, Frame, Status);
         else
            Videolib.Playback.Step_Backward (Navigator, Frame, Status);
         end if;
      end if;
      if Status = Ok then
         Actual := Seeking.Frame_Time (Frame);
         if Actual.Known then
            Rendering.Render (Frame, Image, Report, Status, Options, Budget_Set);
         else
            Status := Timestamp_Unavailable;
         end if;
      end if;
   end Step;

   function Share (Image : Imagelib.Image; Turns : Natural := 0) return Picture is
      W : constant Positive := Image.Width;
      H : constant Positive := Image.Height;
      Across : constant Positive := (if Turns mod 2 = 0 then W else H);
      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
      begin
         if Turns = 0 then
            for Index in Data'Range loop
               Data (Index) := Interfaces.Unsigned_8 (Image.Pixels.Element (Index - 1));
            end loop;
            return;
         end if;
         for Y in 0 .. H - 1 loop
            for X in 0 .. W - 1 loop
               declare
                  Dest : constant Natural :=
                    (case Turns is
                        when 1 => X * H + H - 1 - Y,
                        when 2 => (H - 1 - Y) * W + W - 1 - X,
                        when others => (W - 1 - X) * H + Y);
               begin
                  for C in 0 .. 3 loop
                     Data (1 + 4 * Dest + C) := Interfaces.Unsigned_8 (Image.Pixels.Element (4 * (Y * W + X) + C));
                  end loop;
               end;
            end loop;
         end loop;
      end Fill;
   begin
      return (Across, (if Turns mod 2 = 0 then H else W),
              Guikit.Shared_Bytes.Create (Natural (Image.Pixels.Length), Fill'Access));
   end Share;

   function PNG_Revision (Path : String) return Unbounded_String is
      use GNAT.OS_Lib;
      use type Imagelib.Format;
      Header : Imagelib.Byte_Array (1 .. 8);
      File : File_Descriptor;
      Supported : Boolean;
      N : Integer;
      Before : Unbounded_String;
   begin
      if not Movies.Local_Path (Path) or else Hostkit.Fs.Is_Link (Path) then
         return Null_Unbounded_String;
      end if;
      Before := History.Revision (Path);
      if Length (Before) = 0 then
         return Null_Unbounded_String;
      end if;
      File := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      if File = Invalid_FD then
         return Null_Unbounded_String;
      end if;
      N := Read (File, Header (1)'Address, Header'Length);
      Close (File);
      if Supported and then N = Header'Length and then Imagelib.Detect (Header) = Imagelib.PNG
        and then Before = History.Revision (Path)
      then
         return Before;
      end if;
      return Null_Unbounded_String;
   end PNG_Revision;

   function Save
     (Path : String; Image : Imagelib.Image;
      Confirmed : Unbounded_String := Null_Unbounded_String) return Status_Code is separate;
end Movies.Media;
