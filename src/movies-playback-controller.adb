separate (Movies.Playback)
task body Controller is
   task Encoder is
      pragma Storage_Size (16 * 1024 * 1024);
   end Encoder;

   task body Encoder is
      Picture : Media.Picture;
      Output, Confirmed : Unbounded_String;
      Done : Boolean;
      Status : V.Status_Code;
   begin
      loop
         Bus.Next_Export (Picture, Output, Confirmed, Done);
         exit when Done;
         begin
            declare
               Image : Imagelib.Image;
               Size : constant Positive := Picture.Width * Picture.Height * 4;
            begin
               Image.Width := Picture.Width;
               Image.Height := Picture.Height;
               Image.Pixels.Reserve_Capacity (Ada.Containers.Count_Type (Size));
               for I in 1 .. Size loop
                  Image.Pixels.Append (Imagelib.Byte (Guikit.Shared_Bytes.Element (Picture.Pixels, I)));
               end loop;
               if Length (Confirmed) > 0 and then
                 (Bus.Current.Revision = Confirmed or else
                  (for some Item of Bus.Queue => History.Revision (To_String (Item.Path)) = Confirmed))
               then
                  Status := V.Io_Error;
               else
                  Status := Media.Save (To_String (Output), Image, Confirmed);
               end if;
            end;
         exception
            when Storage_Error => Status := V.Out_Of_Memory;
            when others =>  --  AQ: audited exception boundary, report worker faults to the requester
               Status := V.Invalid_State;
         end;
         Picture := (others => <>);
         Bus.Complete_Export (Status);
      end loop;
   end Encoder;
   Player : P.Player;
   Store : History.Store;
   Signature : History.Name;
   --  An explicit still navigation takes priority over history, even after a privacy change.
   Resume_Point, Navigation_Point : Time;
   External_Script : V.Subtitles.Scripts.Script;
   External_Path, External_Version : History.Name;
   Forget_Current : Boolean := False;
   Items : Queues.Vector;
   Next_Occurrence, Revision : Identity := 0;

   function Name_At (Index : Positive) return String is (To_String (Items (Index).Path));

   procedure Append_Item (Path : String) is
   begin
      Next_Occurrence := Next_Occurrence + 1;
      Items.Append (Queue_Item'(Next_Occurrence, To_Unbounded_String (Path)));
   end Append_Item;
   Model : View;
   S : Snapshot renames Model.Status;
   Raw : Imagelib.Image;
   Serial : Natural := 0;
   Track : V.Track_Id := V.No_Track;
   Refresh : Boolean := False;
   Last_Audio : Ada.Real_Time.Time := Ada.Real_Time.Clock;
   Last_Save : Ada.Real_Time.Time := Last_Audio;
   Silent_Approved : Boolean := False;
   C : Command;
   Found : Boolean;

   --  Inactive tabs own metadata only. The decoder and image buffers belong to the visible tab.
   type Parked is record
      Place : Positive := Positive'Last;
      Status : Snapshot;
      Queue : Queues.Vector;
      Version : History.Name;
      Resume, Navigation : Time;
      Script : V.Subtitles.Scripts.Script;
      Caption_Path, Caption_Version : History.Name;
      Text : V.Track_Id := V.No_Track;
      Forget, Returning, Unloaded : Boolean := False;
   end record;
   package Tab_Lists is new Ada.Containers.Vectors (Positive, Parked);
   Slots : Tab_Lists.Vector := Tab_Lists.To_Vector (1);
   Closed_Tabs : Tab_Lists.Vector;
   Tabs : Tab_State;
   Restored : Boolean := False;

   procedure Forget_Tabs (Erase : Boolean) is
   begin
      for Slot of Slots loop
         Slot.Resume := (others => <>);
         Slot.Forget := Slot.Forget or Erase;
      end loop;
      Closed_Tabs.Clear;
      Tabs.Reopen := False;
      S.Tabs := Tabs;
   end Forget_Tabs;

   procedure Describe_Queue is
   begin
      Model.Parcel := Null_Unbounded_String;
      Tabs.Names (Tabs.Active) :=
        (if S.Index > 0 then To_Unbounded_String (Ada.Directories.Full_Name (Name_At (S.Index)))
         else Null_Unbounded_String);
      S.Tabs := Tabs;
      Revision := Revision + 1;
      S.Queue_Revision := Revision;
      S.Occurrence := (if S.Index = 0 then 0 else Items (S.Index).Id);
      Bus.Publish_Queue (Items);
   end Describe_Queue;

   procedure Recent_Files (Forget : Boolean := False; Accessed : Boolean := False) is
      Rows : Queues.Vector;
   begin
      for I in 1 .. Settings.Get (S.Prefs, Settings.Recent_Limit) loop
         declare
            Path : constant String := History.Recent (Store, I);
         begin
            exit when Path = "";
            Rows.Append (Queue_Item'(Identity (I), To_Unbounded_String (Path)));
         end;
      end loop;
      Bus.Publish_Recent (Rows);
      if not History.Owns_History (Store) then
         return;
      end if;
      while Rows.Last_Index > 10 loop
         Rows.Delete_Last;
      end loop;
      Bus.Offer (Rows, Forget, Accessed);
   end Recent_Files;

   procedure New_Generation is
   begin
      S.Id.Generation := S.Id.Generation + 1;
      Last_Audio := Ada.Real_Time.Clock;
      S.Audio_Position := (others => <>);
   end New_Generation;

   procedure Remember (Accessed : Boolean := False) is
      OK : Boolean;
   begin
      if History.Enabled (Store) and then not Forget_Current and then S.Index > 0
        and then (S.State in Playing | Paused | Ended | Stopped or (Accessed and S.State = Ready))
      then
         Last_Save := Ada.Real_Time.Clock;
         History.Record_Position (Store, Name_At (S.Index), Signature, S, OK);
         Recent_Files (Accessed => Accessed and OK);
         if not OK then
            S.Error := V.Io_Error;
         end if;
      end if;
   end Remember;

   procedure Reset_Presentation is
   begin
      Restored := False;
      Refresh := False;
      Resume_Point := (others => <>);
      Navigation_Point := (others => <>);
      External_Script := V.Subtitles.Scripts.Empty;
      External_Path := Null_Unbounded_String;
      External_Version := Null_Unbounded_String;
      S.External_Captions := False;
   end Reset_Presentation;

   procedure Clear is
      New_Id : constant Stamp := (S.Id.Session + 1, 0);
   begin
      Remember;
      Player.Stop;
      Reset_Presentation;
      Model := (Status => (Id => New_Id, Volume => S.Volume, Muted => S.Muted, Prefs => S.Prefs,
                           others => <>), others => <>);
      S.Remember := History.Enabled (Store);
      Items.Clear;
      Describe_Queue;
      Raw := (others => <>);
      Serial := 0;
   end Clear;

   procedure Select_Defaults is
      use Movies.Settings;
   begin
      S.Audio.Current := Choose (S.Audio, Language'Val (Get (S.Prefs, Audio_Language)));
      S.Text_Tracks.Current := Choose (S.Text_Tracks, Language'Val (Get (S.Prefs, Text_Language)));
      Track := (if S.Text_Tracks.Current > 0 then S.Text_Tracks.Tracks (S.Text_Tracks.Current) else V.No_Track);
   end Select_Defaults;

   procedure Start is
      Restore : constant Boolean := Resume_Point.Known and then S.Seekable and then Allow_Resume
        and then S.Remember and then not Forget_Current and then Settings.Get (S.Prefs, Settings.Resume_Enabled) = 1;
      Initial : constant Time := (if Navigation_Point.Known or not Restore then Navigation_Point else Resume_Point);
   begin
      if not Media.Regular (Name_At (S.Index)) or else Signature /= History.Revision (Name_At (S.Index)) then
         S.Error := V.Unreadable;
         S.State := Failed;
         return;
      end if;
      Silent_Approved := False;
      S.Silent_Prompt := False;
      if Initial.Known and then S.Seekable then
         S.Requested := Initial;
         S.Has_Frame := False;
         Model.Frame := (others => <>);
         Model.Clean := (others => <>);
      end if;
      if not Restored then
         Select_Defaults;
      end if;
      if Restore and not Restored then
         History.Restore_Tracks (Store, Name_At (S.Index), S);
         if S.Text_Tracks.Current > 0 then
            Track := S.Text_Tracks.Tracks (S.Text_Tracks.Current);
         end if;
      end if;
      Last_Save := Ada.Real_Time.Clock;
      Player.Play_File
        (Name_At (S.Index), S.Error, Name_Shown => "Movies", Bounds => Media.Budget (S.Prefs),
         Drop_Late_Frames => Settings.Get (S.Prefs, Settings.Drop_Late) = 1,
         Initial_Speed => S.Speed, Tuning => Tuning (S.Prefs),
         Initial_Device => Settings.Output_Id (S.Prefs),
         Initial_Video => (if S.Video.Current > 0 then S.Video.Tracks (S.Video.Current) else V.No_Track),
         Initial_Audio => (if S.Audio.Current > 0 then S.Audio.Tracks (S.Audio.Current) else V.No_Track),
         Initial_Gain => (if S.Muted then 0 else S.Volume),
         Initial_Position => (if Initial.Known and S.Seekable then Initial.Value else 0));
      --  File I/O is outside the grace interval for starting the device.
      Last_Audio := Ada.Real_Time.Clock;
      Resume_Point := (others => <>);
      Navigation_Point := (others => <>);
      Serial := 0;
      S.State := (if S.Error = V.Ok then Playing else Failed);
      if S.State = Playing and then
        (if Restored then S.Captions else S.Has_Text and Settings.Get (S.Prefs, Settings.Auto_Captions) = 1)
      then
         if S.External_Captions then
            Player.Show_Subtitles (External_Script);
         else
            Player.Show_Subtitles (Track, S.Error);
         end if;
         S.Captions := S.Error = V.Ok;
         Refresh := S.Captions;
      end if;
      Restored := False;
   end Start;

   procedure Load (Path : String; Index : Natural; Hold : Boolean := False) is separate;

   procedure External_Text (Path : String; Attach : Boolean := True) is
      Version : History.Name;
      package Sub renames V.Subtitles;
      Cues : Sub.Cue_Track;
      Format : Sub.Text_Format := Sub.SRT;
      Name : constant String := Ada.Characters.Handling.To_Lower (Path);
   begin
      if Name'Length < 4 or else not Media.Regular (Path) then
         S.Error := V.Unreadable;
         return;
      elsif Name (Name'Last - 3 .. Name'Last) = ".vtt" then
         Format := Sub.WebVTT;
      elsif Name (Name'Last - 3 .. Name'Last) /= ".srt" then
         S.Error := V.Unsupported_Feature;
         return;
      end if;
      Version := History.Revision (Path);
      if not Attach and then (Length (Version) = 0 or else Version /= External_Version) then
         S.Error := V.Unreadable;
         return;
      end if;
      Sub.Parse_File (Path, Format, Cues, S.Error, Bounds => Media.Budget (S.Prefs));
      if S.Error = V.Ok and then Version /= History.Revision (Path) then
         S.Error := V.Unreadable;
      end if;
      if S.Error = V.Ok then
         External_Script := Sub.Scripts.From_Cues (Cues, Format);
         External_Path := To_Unbounded_String (Ada.Directories.Full_Name (Path));
         External_Version := Version;
         if Attach then
            Player.Show_Subtitles (External_Script);
            S.Captions := True;
            Refresh := True;
         end if;
         S.External_Captions := True;
         S.Text_Tracks.Current := 0;
      end if;
   end External_Text;

   procedure Navigate_Still is
      Next : Imagelib.Image;
      Actual : Time;
      Report : V.Thumbnails.Thumbnail_Report;
      Path : constant String := Name_At (S.Index);
   begin
      if not Media.Regular (Path) or else History.Revision (Path) /= Signature then
         S.Error := V.Unreadable;
         return;
      elsif C.Kind in Step_Forward | Step_Backward then
         Media.Step (Path, S.Position.Value, C.Kind = Step_Forward, Actual, Next, S.Error,
                     Media.Budget (S.Prefs));
      else
         S.Requested := (True, Destination (S, C));
         V.Thumbnails.Extract_File (Path,
           (Policy => V.Thumbnails.At_Time, Time => S.Requested.Value, Render => Media.Options, others => <>),
           Next, Report, S.Error, Media.Budget (S.Prefs), Bus.Cancellation);
         Actual := Report.Actual;
      end if;
      if S.Error = V.Ok and then Signature /= History.Revision (Path) then
         S.Error := V.Unreadable;
      end if;
      if S.Error = V.Ok then
         New_Generation;
         S.Position := Actual;
         if C.Kind in Step_Forward | Step_Backward then
            S.Requested := Actual;
         end if;
         Raw := Next;
         Model.Frame := Media.Share (Raw, S.Turns);
         Model.Clean := Model.Frame;
         Navigation_Point := Actual;
      end if;
   end Navigate_Still;

   procedure Cycle (List : in out Selection; Action : P.Control_Kind) is
      Index : constant Positive := Track_Index (List, C.Target);
   begin
      Player.Apply (Action, S.Error, Track => List.Tracks (Index));
      if S.Error = V.Ok then
         List.Current := Index;
         New_Generation;
      end if;
   end Cycle;

   procedure Edit_Queue is
      Index : Natural := S.Index;
      Other : Integer;
   begin
      if C.Target > 0 then
         Index := 0;
         for I in 1 .. Items.Last_Index loop
            if V.Tick (Items (I).Id) = C.Target then
               Index := I;
               exit;
            end if;
         end loop;
      end if;
      if Index = 0 then
         S.Error := V.Invalid_Argument;
         return;
      end if;
      if C.Kind in Move_Up | Move_Down then
         Other := Index + (if C.Kind = Move_Up then -1 else 1);
         if Other not in 1 .. Items.Last_Index then
            S.Error := V.Invalid_Argument;
            return;
         end if;
         Items.Swap (Index, Other);
         if S.Index = Index then
            S.Index := Other;
         elsif S.Index = Other then
            S.Index := Index;
         end if;
      elsif Items.Last_Index = 1 then
         Clear;
         return;
      else
         if Index = S.Index then
            Other := (if Index = Items.Last_Index then Index - 1 else Index + 1);
            Load (Name_At (Other), Other, Hold => S.State /= Playing);
            if S.Error /= V.Ok or else S.Index /= Other then
               return;
            end if;
         end if;
         Items.Delete (Index);
         S.Count := Items.Last_Index;
         if S.Index > Index then
            S.Index := S.Index - 1;
         end if;
      end if;
      Describe_Queue;
   end Edit_Queue;

   procedure Save_Preferences is separate;
   procedure Save_Tabs (Data : out History.Name; Index : Natural := 0) is separate;
   procedure Parse_Tabs (Data : History.Name; Importing : Boolean; Valid : out Boolean) is separate;
   procedure Change_Tab is separate;
   procedure Execute is separate;

   procedure Draw_Captions (Image : in out Imagelib.Image; Drawn : out Boolean; Status : out V.Status_Code) is separate;

   procedure Update is separate;
begin
   if Folder /= null then
      History.Initialize (Store, Folder.all);
      S.Volume := History.Options (Store).Volume;
      S.Muted := History.Options (Store).Muted;
      S.Prefs := History.Options (Store).Display;
      S.Remember := History.Enabled (Store);
      Recent_Files;
   end if;
   loop
      Bus.Take (C, Found);
      if Found then
         exit when C.Kind = Quit;
         Execute;
         if C.Kind = Apply_Settings and C.Target = Save_Dialog then
            Bus.Settings_Result (S.Error);
         end if;
      end if;
      Update;
      Bus.Poll_Export (S);
      Bus.Publish (Model);
      if S.State /= Playing and then not Refresh then
         Bus.Wait_For_Work;
      elsif not Found then
         delay 0.004;
      end if;
   end loop;
   Remember;
   Player.Stop;
   if S.Remember and then Settings.Get (S.Prefs, Settings.Restore_Tabs) = 1 and then History.Owns_History (Store) then
      declare
         Data : History.Name;
      begin
         Save_Tabs (Data);
         if Length (Data) = 0 or else not History.Publish (Store, History.Workspace, Data) then
            S.Error := V.Io_Error;
            Bus.Publish (Model);
         end if;
      end;
   elsif Folder /= null and then C.Origin in History.Window_Index and then History.Joined (Store) then
      declare
         Data : History.Name;
      begin
         Save_Tabs (Data);
         if not History.Save_Window (Store, Folder.all, C.Origin, Data) then
            S.Error := V.Io_Error;
            Bus.Publish (Model);
         end if;
      end;
   end if;
   if C.Target = Save_Window_Size and then Folder /= null then
      declare
         use type Settings.Window_Size;
         Prefs : History.Preferences := History.Options (Store);
         Saved : Boolean;
      begin
         if Settings.Geometry (Prefs.Display) /= Settings.Geometry (C.Prefs) then
            Settings.Resize (Prefs.Display, Settings.Geometry (C.Prefs));
            History.Configure (Store, Prefs, Saved);
         end if;
      end;
   end if;
exception
   when others =>  --  AQ: audited exception boundary, signal failure to the window and propagate
      Bus.Send ((Kind => Quit, others => <>), Found);
      Bus.Publish ((Status => (State => Failed, Error => V.Invalid_State, others => <>), others => <>));
      raise;
end Controller;
