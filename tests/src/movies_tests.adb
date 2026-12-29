with Ada.Command_Line;
with Ada.Directories;
with Ada.Text_IO;
with Ada.Streams.Stream_IO;
with Hostkit.Fs;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Reporter.Text;
with AUnit.Run;
with AUnit.Test_Caller;
with AUnit.Test_Fixtures;
with AUnit.Test_Suites;
with Imagelib;
with Movies.Commands; use Movies.Commands;
with Movies.Media;
with Movies.Chooser;
with Movies.Taskbar;
with Hostkit.App_Tasks;
with Movies.History;
with Movies.Settings;
with Movies.Previews;
with Movies.Viewport;
with Movies.GUI;
with Movies.Localization;
with Guikit.Shared_Bytes;
with Videolib.Limits;
with Videolib.Sources;
with Videolib.Tracks;
with Videolib.Subtitles;
with Videolib.Subtitles.Drawing;
with Videolib.Subtitles.Scripts;
with Videolib.Playback;
with Videolib.Frames;
with Videolib.Rendering;
with Videolib.Seeking;
with Videolib.Readers;
with Videolib.Pixel_Formats;
with GNAT.SHA256;
with Movies.Playback; use Movies.Playback;
with Videolib;
with Videolib_Fixtures.Matroska;
with Videolib_Fixtures.Matroska_Set;

procedure Movies_Tests is
   use type AUnit.Status, Videolib.Tick, Videolib.Status_Code;
   type Context is new AUnit.Test_Fixtures.Test_Fixture with null record;
   package Caller is new AUnit.Test_Caller (Context);
   Root : constant String :=
     (if Ada.Directories.Exists ("movies.gpr") then "../" else "../../") & "videolib/tests/fixtures/";
   Bars : constant String := Root & "generated/y4m_bars_420_32x24.y4m";

   procedure Transitions (T : in out Context) is
      pragma Unreferenced (T);
      S : Snapshot;
      C : Command := (Kind => Seek_By, Target => Videolib.Tick'Last, others => <>);
   begin
      declare
         Chapters : Snapshot := (Seekable => True, Length => (True, 1_000), others => <>);
      begin
         Add_Chapter (Chapters, (False, 50));
         Add_Chapter (Chapters, (True, -1));
         Add_Chapter (Chapters, (True, 1_000));
         Assert (Chapters.Chapter_Count = 0, "reject invalid marks");
         for N in reverse 0 .. 131 loop
            Add_Chapter (Chapters, (True, Videolib.Tick (N)));
         end loop;
         Add_Chapter (Chapters, (True, 131));
         Add_Chapter (Chapters, (True, 22));
         Assert (Chapters.Chapter_Count = 128 and Chapters.Chapters (1) = 0 and Chapters.Chapters (128) = 127,
                 "retain earliest distinct marks");
         Assert (not Adjacent_Chapter (Chapters, True).Known, "no position");
         Chapters.Position := (True, 22);
         Assert (Adjacent_Chapter (Chapters, True).Value = 23 and Adjacent_Chapter (Chapters, False).Value = 21,
                 "strict chapter neighbors");
         Chapters.Position := (True, 0);
         Assert (not Adjacent_Chapter (Chapters, False).Known, "before first chapter");
         Chapters.Seekable := False;
         Assert (not Adjacent_Chapter (Chapters, True).Known, "nonseekable chapter");
      end;
      Assert (Smoke, "fake clock");
      for State in Phase loop
         declare
            Pair : constant Selection := (Count => 2, Current => 1, Tracks => [1, 2, others => 0], others => <>);
            Model : constant Snapshot :=
              (State => State, Seekable => True, Position => (True, 123), Has_Frame => True, Audible => True,
               Has_Audio => True, Has_Text => True, Video => Pair, Audio => Pair, Text_Tracks => Pair,
               Count => 3, Index => 2, Occurrence => 1, Remember => True, others => <>);
         begin
            for Kind in Action loop
               declare
                  Request : constant Command :=
                    (Kind => Kind, Target => 2, Path => To_Unbounded_String ("test"), others => <>);
                  Allowed : constant Boolean := State /= Closing and then
                    (case Kind is
                        when Quit | Open_Files | Queue_Add | Clear_History | Toggle_History | Open_Recent |
                             Apply_Settings | Previous_Item | Next_Item | Move_Up | Move_Down | Set_Repeat |
                             Select_Item | Queue_Remove => True,
                        when New_Tab => State /= Opening,
                        when Select_Tab .. Close_Right => False,
                        when Close_Media => State /= Empty,
                        when Play => State in Ready | Paused | Stopped | Ended,
                        when Pause => State = Playing,
                        when Stop => State in Opening | Ready | Playing | Seeking | Paused | Ended,
                        when Toggle_Play | Rotate | Save_Screenshot =>
                           State in Ready | Playing | Paused | Stopped | Ended,
                        when Seek_To | Seek_By => State in Ready | Playing | Paused | Ended,
                        when Step_Forward | Step_Backward => State in Ready | Paused,
                        when Next_Subtitle | Open_Subtitle | Subtitles => State in Playing | Paused | Ended,
                        when Adjust_Rate => False,  --  Target 2 is not a single step.
                        when Set_Volume | Adjust_Volume | Toggle_Mute | Set_Rate | Select_Device |
                             Next_Audio | Next_Video =>
                           State in Playing | Paused);
               begin
                  Assert (Enabled (Model, Request) = Allowed, State'Image & " " & Kind'Image);
               end;
            end loop;
         end;
      end loop;
      Movies.Settings.Set_Output (S.Prefs, "alsa_output.test");
      Assert (Enabled (S, (Kind => Select_Device, others => <>)), "clear unavailable sink");
      Movies.Settings.Set_Output (S.Prefs, "");
      for Status in Videolib.Status_Code loop
         Assert (Movies.Localization.Diagnostic (Status)'Length > Status'Image'Length, "diagnostic");
      end loop;
      for State in Phase loop
         S.State := State;
         Assert (Enabled (S, (Kind => Pause, others => <>)) = (State = Playing), State'Image);
         Assert (Enabled (S, (Kind => Play, others => <>)) = (State in Ready | Paused | Stopped), State'Image);
         Assert (not Enabled (S, C), "no seek capability");
      end loop;
      S.State := Paused;
      S.Seekable := True;
      S.Has_Audio := True;
      Assert (Enabled (S, (Kind => Toggle_Mute, others => <>)), "mute available");
      Assert (not Enabled (S, (Kind => Set_Volume, Target => 101, others => <>)), "gain limit");
      Assert (not Enabled (S, (Kind => Set_Rate, Target => 7, others => <>)), "unlisted rate");
      Assert (not Enabled (S, (Kind => Select_Device, others => <>)), "no device");
      declare
         use type Videolib.Track_Id;
         Mute : constant Command := (Kind => Toggle_Mute, others => <>);
      begin
         for Level in 0 .. 100 loop
            S.Muted := True;
            Assert (Gain_For (S, (Kind => Set_Volume, Target => Videolib.Tick (Level), others => <>)) =
                    (Level, Level, False), "volume restores output");
            S.Volume := Level;
            Assert (Gain_For (S, (Kind => Adjust_Volume, Target => 5, others => <>)).Volume =
                      Integer'Min (100, Level + 5), "relative gain clamps");
            Assert (Gain_For (S, Mute) = (Level, Level, False), "recover gain");
            S.Muted := False;
            Assert (Gain_For (S, Mute) = (Level, 0, True), "mute preserves volume");
         end loop;
         S.Audio := (Tracks => [7, 42, others => 0], Count => 2, Current => 2, others => <>);
         Assert (S.Audio.Tracks (Track_Index (S.Audio, 0)) = 7 and
                 S.Audio.Tracks (Track_Index (S.Audio, 2)) = 42, "track mapping");
         S.Audio.Current := 1;
      end;
      Assert (Enabled (S, (Kind => Next_Audio, others => <>)), "audio switch");
      Assert (Enabled (S, (Kind => Next_Audio, Target => 2, others => <>)), "choose second");
      Assert (not Enabled (S, (Kind => Next_Audio, Target => 3, others => <>)), "invalid track");
      Assert (not Enabled (S, (Kind => Next_Audio, Target => -1, others => <>)), "negative track");
      Assert (not Enabled (S, C), "unknown position");
      S.Position := (True, 123);
      Assert (Destination (S, C) = Videolib.Tick'Last, "saturate");
      C.Target := Videolib.Tick'First;
      Assert (Destination (S, C) = 0, "negative");
      S.Length := (True, 0);
      C.Target := 1;
      Assert (Destination (S, C) = 0, "known zero");
      Assert (At_Pixel (Videolib.Tick'Last, Positive'Last, Positive'Last) = Videolib.Tick'Last, "large scale");
      S.Id.Session := 2;
      Assert (not Enabled (S, C), "stale session");
   end Transitions;

   procedure Preferences (T : in out Context) is
      pragma Unreferenced (T);
      use Movies.Settings;
      Draft, Defaults : Values;
   begin
      Assert (Valid_Output ("") and Valid_Output ([1 .. 255 => 'a']) and not Valid_Output ([1 .. 256 => 'a'])
              and not Valid_Output ("abc" & ASCII.LF) and not Valid_Output ("abc"""), "sink bounds");
      for Key in Field loop
         for Forward in Boolean loop
            Draft := Defaults;
            for I in 1 .. 610 loop
               Change (Draft, Key, Forward);
               Assert (Label (Draft, Key)'Length > 3, Key'Image);
            end loop;
            declare
               Saved : constant Values := Draft;
            begin
               Set (Draft, Key, (if Forward then Integer'Last else Integer'First));
               Assert (False, "bad value accepted");
            exception
               when Constraint_Error => Assert (Saved = Draft, "partial change");
            end;
         end loop;
      end loop;
      declare
         Map : Bindings := Mapping (Draft);
         use type Keys.Key;
      begin
         for Command in Shortcut loop
            Assert (Resolve (Draft, Map (Command), Default_Masks (Command)) = Command_Keys (Command),
                    "default shortcut");
            Assert (Caption (Command)'Length > 1, "shortcut name");
         end loop;
         for Bad in 1 .. 2 loop
            Map (Open_File) := (if Bad = 1 then Keys.A else Keys.Escape);
            begin
               Bind (Draft, Map);
               Assert (False, "bad key accepted");
            exception
               when Constraint_Error => Assert (Mapping (Draft) = Movies.Settings.Defaults, "map unchanged");
            end;
         end loop;
         Map (Open_File) := Keys.E;
         Bind (Draft, Map);
         Assert (Resolve (Draft, Keys.E) = Keys.O and Resolve (Draft, Keys.O) = Keys.Unknown, "remap");
      end;
      declare
         Tracks : Selection;
         Languages : Values;
         Codes : constant array (English .. Language'Last) of String (1 .. 3) :=
           ["eng", "dan", "deu", "ara", "spa", "fas", "fin", "fra", "heb", "ita", "nob", "nld", "por",
            "swe", "urd", "yid"];
      begin
         Assert (Choose (Tracks, German) = 0, "empty track list");
         Assert (Identify ("en-US") = English and Identify ("ENG") = English, "English aliases");
         Assert (Identify ("da_DK") = Danish and Identify ("dan") = Danish, "Danish aliases");
         Assert (Identify ("deu") = German and Identify ("GER") = German, "German aliases");
         Assert (Identify ("engx") = Automatic and Identify ("und") = Automatic, "unknown language");
         Assert (Language'Pos (English) = 1 and Language'Pos (Danish) = 2 and Language'Pos (German) = 3,
                 "legacy language settings");
         Assert (Identify ("per") = Persian and Identify ("fre") = French and Identify ("dut") = Dutch
                 and Identify ("iw") = Hebrew and Identify ("ji") = Yiddish and Identify ("no_NO") = Norwegian,
                 "alternate language codes");
         for L in Codes'Range loop
            Assert (Identify (Language_Code (L) & "-XX") = L and Identify (Codes (L)) = L, L'Image);
            for K in Field loop
               if K in Locale | Audio_Language | Text_Language then
                  Set (Languages, K, Language'Pos (L));
                  Assert (Get (Languages, K) = Language'Pos (L), K'Image);
               end if;
            end loop;
            Movies.Localization.Select_Locale (Get (Languages, Locale));
            Assert (Movies.Localization.Right_To_Left = (L in Arabic | Persian | Hebrew | Urdu | Yiddish),
                    "layout direction " & L'Image);
            Assert (Movies.Localization.Text ("commands") /= "commands" and Language_Name (L)'Length > 0,
                    "language catalogue " & L'Image);
         end loop;
         Movies.Localization.Select_Locale (0);
         Tracks.Count := 3;
         Tracks.Languages := [1 => English, 2 => Danish, 3 => English, others => Automatic];
         Assert (Choose (Tracks, German) = 1, "first playable fallback");
         Tracks.Preferred := 3;
         Assert (Choose (Tracks, German) = 3 and Choose (Tracks, English) = 3, "container default");
         Assert (Choose (Tracks, Danish) = 2, "language over default");
      end;
      Change (Defaults, Theme, False);
      Assert (Get (Defaults, Theme) = 2, "wrap theme");
      Change (Defaults, Theme, True);
      Assert (Get (Defaults, Theme) = 0, "wrap theme forward");
      Set (Defaults, Delay_Ms, 9999);
      Change (Defaults, Delay_Ms, True);
      Assert (Get (Defaults, Delay_Ms) = 10000, "clip offset");
   end Preferences;

   procedure Manual_Clock (T : in out Context) is
      pragma Unreferenced (T);
      package P renames Videolib.Playback;
      Clock : aliased P.Manual_Clock;
      Session : P.Session;
      Frame : Videolib.Frames.Frame;
      Code : Videolib.Status_Code;
   begin
      --  Session finalizes before its clock goes out of scope.
      P.Open_File (Session, Bars, Code, Time => Clock'Unchecked_Access);
      Assert (Code = Videolib.Ok, "open with simulated clock");
      P.Play (Session, Code);
      Assert (Code = Videolib.Ok, "manual play");
      P.Poll (Session, Frame, Code);
      Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Frame).Value = 0, "first");
      declare
         use type Guikit.Shared_Bytes.Bytes;
         Direct : Movies.Media.Picture;
         Image : Imagelib.Image;
         Report : Videolib.Rendering.Render_Report;
      begin
         Videolib.Rendering.Render (Frame, Image, Report, Code, Movies.Media.Options, Movies.Media.Bounds);
         Assert (Code = Videolib.Ok, "reference render");
         Movies.Media.Present (Frame, Direct, Code);
         Assert (Code = Videolib.Ok and then Direct.Pixels = Movies.Media.Share (Image).Pixels, "direct render");
      end;
      Clock.Advance (39_999_999);
      P.Poll (Session, Frame, Code);
      Assert (Code = Videolib.Would_Block, "no early frame");
      Clock.Advance (1);
      P.Poll (Session, Frame, Code);
      Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Frame).Value = 40_000_000, "due");
      P.Pause (Session, Code);
      Clock.Advance (7_200_000_000_000);
      Assert (Code = Videolib.Ok and P.Position (Session).Value = 40_000_000, "paused for two hours");
      P.Play (Session, Code);
      Clock.Advance (40_000_000);
      P.Poll (Session, Frame, Code);
      Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Frame).Value = 80_000_000, "resume");
   end Manual_Clock;

   procedure Mailbox (T : in out Context) is
      pragma Unreferenced (T);
      Bus : Channel;
      OK : Boolean;
      C : Command;
   begin
      for I in 1 .. 100 loop
         Bus.Send ((Kind => Seek_To, Target => Videolib.Tick (I), others => <>), OK);
         Assert (OK, "seek coalescing");
      end loop;
      Bus.Take (C, OK);
      Assert (OK and C.Target = 100, "latest seek");
      for I in 1 .. 65 loop
         Bus.Send ((Kind => Pause, others => <>), OK);
         Assert (OK = (I <= 64), "capacity");
      end loop;
      Bus.Send ((Kind => Stop, others => <>), OK);
      Assert (OK, "reserved stop");
      Bus.Take (C, OK);
      Assert (OK and C.Kind = Stop, "stop first");
      Bus.Take (C, OK);
      Assert (not OK, "queue cleared");
      for I in 1 .. 64 loop
         Bus.Send ((Kind => Clear_History, others => <>), OK);
         Assert (OK, "privacy queue capacity");
      end loop;
      Bus.Send ((Kind => Stop, others => <>), OK);
      Bus.Send ((Kind => Quit, others => <>), OK);
      for I in 1 .. 64 loop
         Bus.Take (C, OK);
         Assert (OK and C.Kind = Clear_History, "privacy command survived");
      end loop;
      Bus.Take (C, OK);
      Assert (OK and C.Kind = Quit, "reserved quit");
      Bus.Send ((Kind => Stop, others => <>), OK);
      Assert (not OK, "shutdown final");
      for Pending in Action loop
         if Pending not in Quit | Clear_History | Toggle_History | Apply_Settings | Save_Screenshot then
            declare
               Work : Channel;
            begin
               Work.Send ((Kind => Pending, others => <>), OK);
               Assert (OK, "enqueue " & Pending'Image);
               Work.Send ((Kind => Quit, others => <>), OK);
               Work.Take (C, OK);
               Assert (OK and C.Kind = Quit, "quit preempts " & Pending'Image);
               Work.Take (C, OK);
               Assert (not OK, "no command after quit");
            end;
         end if;
      end loop;
   end Mailbox;

   procedure Decode (T : in out Context) is
      pragma Unreferenced (T);
      Image : Imagelib.Image;
      S : Snapshot;
      Track : Videolib.Track_Id;
      procedure Check (Name : String; Width, Height : Positive) is
      begin
         Movies.Media.Prepare (Root & Name, S, Track, Image);
         Assert (S.Error = Videolib.Ok and S.Has_Frame, Name & S.Error'Image);
         Assert (Image.Width = Width and Image.Height = Height, Name & Image.Width'Image & Image.Height'Image);
      end Check;
   begin
      declare
         use Videolib.Tracks;
         Stream : Track_Info;
      begin
         Stream.Codec := Videolib.AVC;
         Stream.Codec_Private := [1, 100, 0, 40, 255, 225, 0];
         Assert (Profile (Stream) = "High level_idc 40", "AVC profile");
         Stream.Codec_Private := [1, 100];
         Assert (Profile (Stream) = "", "short configuration");
         Stream.Codec := Videolib.AAC;
         Stream.Codec_Private := [16#12#, 16#10#];
         Assert (Profile (Stream) = "AAC LC", "audio profile");
      end;
      Check ("generated/y4m_bars_420_32x24.y4m", 32, 24);
      declare
         use type Guikit.Shared_Bytes.Bytes;
         P : constant Movies.Media.Picture := Movies.Media.Share (Image);
         Left : constant Movies.Media.Picture := Movies.Media.Share (Image, 3);
         Right : constant Movies.Media.Picture := Movies.Media.Share (Image, 1);
         Half : constant Movies.Media.Picture := Movies.Media.Share (Image, 2);
         use type Imagelib.Byte;
      begin
         Assert (Left.Width = P.Height and Right.Height = P.Width, "quarter turns swap axes");
         Assert (Half.Width = P.Width and Left.Pixels /= Right.Pixels, "direction changes pixels");
         for C in 0 .. 3 loop
            Assert (Imagelib.Byte (Guikit.Shared_Bytes.Element (Half.Pixels, 1 + C)) =
                    Image.Pixels.Element (32 * 24 * 4 - 4 + C),
                    "half turn retains RGBA order");
         end loop;
      end;
      Movies.Media.Step (Bars, 0, True, S.Position, Image, S.Error);
      Assert (S.Error = Videolib.Ok and S.Position.Value = 40_000_000, "forward");
      Movies.Media.Step (Bars, 40_000_000, False, S.Position, Image, S.Error);
      Assert (S.Error = Videolib.Ok and S.Position.Value = 0, "backward");
      Check ("coded/vp9_pq.webm", 128, 96);
      Check ("generated/mkv_raw_laced_8x6.mkv", 16, 6);
      Assert (Index (S.Details, "MATROSKA") = 1 and Index (S.Details, "RAW_VIDEO") > 0
              and Index (S.Details, "AVC") > 0 and Index (S.Details, "? fps") > 0,
              "container, distinct codecs and unknown rate");
      Assert (S.Has_Text and S.Chapter_Count > 0, "text track and chapters");
      declare
         use type Movies.Settings.Language;
      begin
         Assert (S.Audio.Languages (1) = Movies.Settings.English, "audio metadata");
         Assert (S.Text_Tracks.Languages (1) = Movies.Settings.Danish, "text metadata");
      end;
      Check ("generated/avi_rgb24_bottomup_5x3.avi", 5, 3);
      Check ("generated/mov_raw_rgb24_5x3.mov", 5, 3);
      Check ("generated/gif_disposal_12x8.gif", 12, 8);
      Check ("generated/ivf_vp8_references_44x30.ivf", 44, 30);
      Check ("ffv1/ffv1_rgb_range_crc_16x16.mkv", 16, 16);
      Check ("generated/avi_mjpeg_audio_32x16.avi", 28, 16);
      Assert (S.Has_Audio, "sound track");
      Assert (not Movies.Media.Regular ("https://example.invalid/a"), "remote");
      Assert (not Movies.Media.Regular (Root), "folder");
      Assert (Movies.Media.Save ("https://example.invalid", Image) = Videolib.Invalid_Argument, "bad output");
      Movies.Media.Step (Root, 0, True, S.Position, Image, S.Error);
      Assert (S.Error = Videolib.Unreadable, "step refuses directory");
      Movies.Media.Prepare ("alire.toml", S, Track, Image);
      Assert (S.Error /= Videolib.Ok and not S.Has_Frame, "invalid media");
   end Decode;

   procedure Persistence (T : in out Context) is
      pragma Unreferenced (T);
      package H renames Movies.History;
      Folder : constant String := (if Ada.Directories.Exists ("movies.gpr") then "tests/" else "") &
        "obj/history-test";
      Path : constant String := Folder & "/source";
      File : Ada.Text_IO.File_Type;
      OK : Boolean;
      State : Snapshot := (State => Paused, Position => (True, 123), others => <>);
      procedure Write (Target, Value : String) is
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Target);
         Ada.Text_IO.Put_Line (File, Value);
         Ada.Text_IO.Close (File);
      end Write;
   begin
      if not Ada.Directories.Exists (Folder) then
         Ada.Directories.Create_Directory (Folder);
      end if;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = false");
      Write (Folder & "/history.json", "{""schema"":1,""recent"":[]}");
      Write (Path, "old revision");
      Assert (Length (H.Revision (Path & ".missing")) = 0, "missing identity");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, "");
         H.Set_Enabled (Store, True, OK);
         Assert (not OK, "empty directory");
      end;
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         Assert (not H.Enabled (Store), "private by default");
         declare
            Choices : H.Preferences := (Volume => 35, Muted => True, others => <>);
         begin
            for Key in Movies.Settings.Stored_Field loop
               Movies.Settings.Change (Choices.Display, Key, True);
            end loop;
            Movies.Settings.Set (Choices.Display, Movies.Settings.Seek_Seconds, 10);
            Movies.Settings.Set (Choices.Display, Movies.Settings.Recent_Limit, 2);
            Movies.Settings.Bind (Choices.Display,
              [Movies.Settings.Defaults with delta Movies.Settings.Open_File => Movies.Settings.Keys.E],
              [Movies.Settings.Default_Masks with delta Movies.Settings.Open_File => 7]);
            Movies.Settings.Set_Output (Choices.Display, "alsa_output.pci-123.stereo");
            H.Configure (Store, Choices, OK);
         end;
         Assert (OK, "save preferences");
         H.Set_Enabled (Store, True, OK);
         Assert (OK and then H.Enabled (Store), "enable");
         H.Record_Position (Store, Path, Null_Unbounded_String, State, OK);
         Assert (not OK, "missing signature");
         State.Audio := (Tracks => [1 => 42, others => 0], Count => 1, Current => 1, others => <>);
         H.Record_Position (Store, Bars, H.Revision (Bars), State, OK);
         Assert (OK, "second source");
         H.Record_Position (Store, Path, H.Revision (Path), State, OK);
         Assert (OK, "save");
         H.Record_Position (Store, Path, H.Revision (Path), (State => Ready, others => <>), OK);
         Assert (OK and then H.Resume (Store, Path).Value = 123, "opening paused preserves playback");
         declare
            Other : H.Store;
         begin
            H.Initialize (Other, Folder);
            H.Clear (Other, OK);
            Assert (not OK, "competing writer cannot clear history");
         end;
         H.Set_Enabled (Store, False, OK);
         Assert (OK and then H.Recent (Store, 1) = "" and then not H.Resume (Store, Path).Known,
                 "disabled history is private");
         H.Record_Position (Store, Bars, H.Revision (Bars), State, OK);
         Assert (not OK, "disabled history cannot record");
         H.Set_Enabled (Store, True, OK);
         Assert (OK, "re-enable history");
         Write (Folder & "/history.json.tmp 1", "{");
      end;
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         Assert (H.Options (Store).Muted and H.Options (Store).Volume = 35 and
                 Movies.Settings.Get (H.Options (Store).Display, Movies.Settings.Seek_Seconds) = 10 and
                 Movies.Settings.Get (H.Options (Store).Display, Movies.Settings.Recent_Limit) = 2, "restart");
         declare
            use Movies.Settings;
            Expected : Values;
         begin
            for Key in Stored_Field loop
               Change (Expected, Key, True);
            end loop;
            Set_Output (Expected, "alsa_output.pci-123.stereo");
            Set (Expected, Seek_Seconds, 10);
            Set (Expected, Recent_Limit, 2);
            Bind (Expected, [Defaults with delta Open_File => Keys.E],
                  [Default_Masks with delta Open_File => 7]);
            Assert (H.Options (Store).Display = Expected, "all settings survive restart");
         end;
         Assert (H.Resume (Store, Path).Value = 123, "resume across restart");
         State.Audio := (Tracks => [1 => 5, 2 => 42, others => 0], Count => 2, Current => 1, others => <>);
         H.Restore_Tracks (Store, Path, State);
         Assert (State.Audio.Current = 2, "match track ID after reorder");
         State.Audio.Tracks (2) := 77;
         State.Audio.Current := 1;
         H.Restore_Tracks (Store, Path, State);
         Assert (State.Audio.Current = 1, "keep fallback when saved track absent");
         Assert (H.Recent (Store, 1) = Ada.Directories.Full_Name (Path), "recent");
         Write (Path, "different revision");
         Assert (not H.Resume (Store, Path).Known, "modified media");
         H.Clear (Store, OK);
         Assert (OK and then H.Recent (Store, 1) = "", "clear");
         Assert (Ada.Directories.Exists (Folder & "/history.json.tmp 1"), "abandoned temporary retained");
         Ada.Directories.Delete_File (Folder & "/history.json.tmp 1");
      end;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true" & ASCII.LF & "recent_limit = 1");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         H.Record_Position (Store, Path, H.Revision (Path), State, OK);
         Assert (OK, "first resume");
         H.Record_Position (Store, Bars, H.Revision (Bars), State, OK);
         Assert (OK and then H.Recent (Store, 2) = "" and then H.Resume (Store, Path).Known,
                 "recent limit independent of resume");
      end;
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         Assert (H.Recent (Store, 2) = "" and then H.Resume (Store, Path).Value = 123, "older resume on disk");
         H.Record_Position (Store, Path, H.Revision (Path), (State => Ready, others => <>), OK);
         Assert (OK and then H.Recent (Store, 1) = Ada.Directories.Full_Name (Path)
                 and then H.Resume (Store, Bars).Known, "promotion keeps displaced item");
         H.Clear (Store, OK);
         Assert (OK and then not H.Resume (Store, Bars).Known, "clear removes older records");
      end;
      for Count in H.Resume_Limit .. H.Resume_Limit + 1 loop
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Folder & "/history.json");
         Ada.Text_IO.Put (File, "{""schema"":1,""recent"":[],""resume"":[");
         for I in 1 .. Count loop
            if I > 1 then
               Ada.Text_IO.Put (File, ",");
            end if;
            Ada.Text_IO.Put (File, "{""path"":""clip" & I'Image & """,""revision"":""v"",""ns"":1}");
         end loop;
         Ada.Text_IO.Put_Line (File, "]}");
         Ada.Text_IO.Close (File);
         declare
            Store : H.Store;
         begin
            H.Initialize (Store, Folder);
            Assert (H.Enabled (Store) = (Count = H.Resume_Limit), "500 record capacity and overflow rejection");
            if H.Enabled (Store) then
               H.Record_Position (Store, Path, H.Revision (Path), State, OK);
               Assert (OK and then H.Resume (Store, Path).Known, "eviction at capacity");
            end if;
         end;
      end loop;
      Write (Folder & "/history.json", "{""schema"":1,""recent"":[]}");
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = false" & ASCII.LF &
             "key_theme_mode = ""T""" & ASCII.LF & "key_inspector = ""I""" & ASCII.LF &
             "key_close_file = ""W""" & ASCII.LF & "key_fullscreen = ""F""" & ASCII.LF &
             "key_add_file = ""Ctrl+Shift+N""" & ASCII.LF &
             "key_open_file = ""Ctrl+W""");
      declare
         use Movies.Settings;
         Store : H.Store;
         Draft : Values;
      begin
         H.Initialize (Store, Folder);
         Draft := H.Options (Store).Display;
         Assert (Binding (Draft, Theme_Mode) = "F7" and Binding (Draft, Inspector) = "Ctrl+4" and
                 Binding (Draft, Settings_Panel) = "Ctrl+," and Binding (Draft, Fullscreen) = "F11",
                 "migrate old defaults to Files shortcuts");
         Assert (Binding (Draft, Open_File) = "Ctrl+W" and Binding (Draft, Close_File) = "W",
                 "keep a conflicting user assignment");
         Assert (Binding (Draft, Add_File) = "Ctrl+Shift+N" and Binding (Draft, Detach_Tab) /= "Ctrl+Shift+N",
                 "preserve a binding introduced before tab shortcuts");
      end;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = 8");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         H.Set_Enabled (Store, True, OK);
         Assert (not OK, "bad type protected");
      end;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true");
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true" & ASCII.LF & "volume = 101");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         Assert (not H.Enabled (Store) and H.Options (Store).Volume = 100, "invalid preferences rejected");
      end;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true");
      for I in 1 .. 4 loop
         Write (Folder & "/history.json", "{""schema"":1,""recent"":" &
                (case I is
                    when 1 => "false",
                    when 2 => "[{}]",
                    when 3 => "[{""path"":""x"",""revision"":""y"",""ns"":-1}]",
                    when others => "[{""path"":"""",""revision"":""y"",""ns"":0}]") & "}");
         declare
            Store : H.Store;
         begin
            H.Initialize (Store, Folder);
            Assert (not H.Enabled (Store), "malformed history" & I'Image);
         end;
      end loop;
      Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true" & ASCII.LF &
             "retention_days = 7");
      Write (Folder & "/history.json", "{""schema"":1,""recent"":[{""path"":""old"",""revision"":""r""," &
             """ns"":1,""saved_at"":1}]}");
      for Pass in 1 .. 2 loop
         declare
            Store : H.Store;
         begin
            H.Initialize (Store, Folder);
            Assert (H.Enabled (Store) and then H.Recent (Store, 1) = "", "expired entry" & Pass'Image);
         end;
         Write (Folder & "/settings.toml", "schema = 1" & ASCII.LF & "remember = true");
      end loop;
      Write (Folder & "/history.json", "{""schema"":1,""recent"":[");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         H.Clear (Store, OK);
         Assert (not OK and then not H.Enabled (Store), "protect truncated history");
      end;
      Write (Folder & "/history.json", "{""schema"":2,""recent"":[]}");
      declare
         Store : H.Store;
      begin
         H.Initialize (Store, Folder);
         H.Clear (Store, OK);
         Assert (not OK, "protect newer schema");
      end;
   end Persistence;

   procedure Cancellation (T : in out Context) is
      pragma Unreferenced (T);
      Bus : Channel;
      Token : constant Videolib.Limits.Cancellation_Token := Bus.Cancellation;
      Image : Imagelib.Image;
      S : Snapshot;
      Track : Videolib.Track_Id;
      OK : Boolean;
   begin
      Bus.Send ((Kind => Close_Media, others => <>), OK);
      Assert (OK and then Videolib.Limits.Is_Cancelled (Token), "close cancels");
      Movies.Media.Prepare (Bars, S, Track, Image, Token);
      Assert (S.Error = Videolib.Cancelled and not S.Has_Frame, "cancel before open");
      Assert (not Videolib.Limits.Is_Cancelled (Bus.Cancellation), "fresh candidate");
   end Cancellation;

   procedure Geometry (T : in out Context) is
      pragma Unreferenced (T);
      use Movies.Viewport;
      Edges : constant array (Positive range <>) of Extent := [0, 1, 3, 241, 719, 1_920, 16_384];
      Sources : constant array (Positive range <>) of Source_Size := [1, 3, 17, 33, 1_080, 8_192];
   begin
      Assert (Place (16, 9, 640, 480, 0) = (0, 60, 640, 360), "letterbox");
      Assert (Place (16, 9, 640, 480, 5) = (-106, 0, 853, 480), "center crop");
      Assert (Place (9, 16, 640, 480, 0) = (185, 0, 270, 480), "portrait");
      Assert (Place (33, 17, 65, 33, 2) = (0, 0, 66, 34), "odd crop");
      for W of Edges loop
         for H of Edges loop
            for A of Sources loop
               for B of Sources loop
                  for Z in Mode loop
                     declare
                        R : constant Rectangle := Place (A, B, W, H, Z);
                     begin
                        if W = 0 or H = 0 then
                           Assert (R = (0, 0, 0, 0), "empty surface");
                        else
                           Assert (R.Width > 0 and R.Height > 0 and abs (2 * R.X + R.Width - W) <= 1
                                   and abs (2 * R.Y + R.Height - H) <= 1, "bounded rounding");
                           case Z is
                              when 0 => Assert (R.Width <= W and R.Height <= H, "fit clipped");
                              when 5 => Assert (R.Width >= W and R.Height >= H, "fill uncovered");
                              when others => Assert (R.Width = A * Z and R.Height = B * Z, "integer scale");
                           end case;
                        end if;
                     end;
                  end loop;
               end loop;
            end loop;
         end loop;
      end loop;
   end Geometry;

   procedure Seek_Pixels (T : in out Context) is
      pragma Unreferenced (T);
      package P renames Videolib.Playback;
      Player : P.Session;
      Frame : Videolib.Frames.Frame;
      Code : Videolib.Status_Code;
      procedure Expect (Hash : String) is
         Data : String (1 .. 768);
         N : Natural := 0;
      begin
         Assert (Code = Videolib.Ok and then not Frame.Is_Null, "seek or step " & Code'Image);
         for Plane in Videolib.Pixel_Formats.Plane_Number range 1 .. 3 loop
            for Y in 0 .. 15 loop
               for X in 0 .. 15 loop
                  N := N + 1;
                  Data (N) := Character'Val (Frame.Sample (Plane, X, Y));
               end loop;
            end loop;
         end loop;
         Assert (GNAT.SHA256.Digest (Data) = Hash, "wrong frame pixels");
      end Expect;
      First : constant String := "cf75e8c56a7573efad916c5b6a1c02a17c2a96b9e9f0374ca309266422fe7112";
      Seventh : constant String := "d24c120ddb1728fc472eb0761bc6dc64353e9a72ed7980d0f21ee6935d905cd8";
   begin
      P.Open_File (Player, Root & "generated/y4m_gradient_444_16x16.y4m", Code, Bounds => Movies.Media.Bounds);
      Assert (Code = Videolib.Ok, "open gradient");
      P.Seek (Player, 0, Videolib.Readers.Exact_At_Or_After, Frame, Code);
      Expect (First);
      P.Step_Forward (Player, Frame, Code);
      Expect ("813db12eacdffb9b1b11913201f382c83a593638c757b952c49c6e56b01b6ffe");
      P.Step_Backward (Player, Frame, Code);
      Expect (First);
      P.Seek (Player, 249_999_999, Videolib.Readers.Exact_At_Or_After, Frame, Code);
      Expect (Seventh);
      P.Step_Forward (Player, Frame, Code);
      Expect ("a0deb00e81c17ca917a9c8fbe9ccbea313cfeb62bc2ddae998c25ed538d079de");
      P.Step_Forward (Player, Frame, Code);
      Assert (Code = Videolib.End_Of_Stream, "end boundary");
      P.Step_Backward (Player, Frame, Code);
      Expect (Seventh);
      declare
         Path : constant String := Root & "coded/mpeg4_weighted.mp4";
         Times : array (1 .. 5) of Videolib.Tick;
         Hashes : array (Times'Range) of GNAT.SHA256.Message_Digest;
         function Luma return String is
            Bytes : String (1 .. 128 * 96);
         begin
            for Y in 0 .. 95 loop
               for X in 0 .. 127 loop
                  Bytes (1 + Y * 128 + X) := Character'Val (Frame.Sample (1, X, Y));
               end loop;
            end loop;
            return GNAT.SHA256.Digest (Bytes);
         end Luma;
      begin
         P.Close (Player);
         P.Open_File (Player, Path, Code, Bounds => Movies.Media.Bounds);
         Assert (Code = Videolib.Ok, "open reordered " & Code'Image);
         P.Seek (Player, 0, Videolib.Readers.Exact_At_Or_After, Frame, Code);
         for I in Times'Range loop
            if I > 1 then
               P.Step_Forward (Player, Frame, Code);
            end if;
            Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Frame).Known, "step " & Code'Image);
            Times (I) := Videolib.Seeking.Frame_Time (Frame).Value;
            Hashes (I) := Luma;
            Assert (I = 1 or else Times (I) > Times (I - 1), "presentation order");
         end loop;
         for I in reverse Times'Range loop
            P.Seek (Player, Times (I), Videolib.Readers.Exact_At_Or_After, Frame, Code);
            Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Frame).Value = Times (I)
                    and then Luma = Hashes (I), "reordered seek" & I'Image & " " & Code'Image);
         end loop;
         P.Close (Player);
         P.Open_File (Player, Path, Code, Bounds => (Movies.Media.Bounds with delta Max_Seek_Scan_Packets => 1));
         Assert (Code = Videolib.Ok, "bounded open");
         P.Seek (Player, Times (4), Videolib.Readers.Exact_At_Or_After, Frame, Code);
         Assert (Code = Videolib.Over_Limit and then Frame.Is_Null, "seek scan cap " & Code'Image);
      end;
   end Seek_Pixels;

   procedure Timeline_Preview (T : in out Context) is
      pragma Unreferenced (T);
      package P renames Movies.Previews;
      package Play renames Videolib.Playback;
      Clock : aliased Play.Manual_Clock;
      Active : Play.Session;
      Current : Videolib.Frames.Frame;
      Code : Videolib.Status_Code;
      Bus : aliased P.Mailbox;
      Worker : P.Worker (Bus'Access);
      R : P.Result;
      Id : constant Stamp := (1, 100);
      Revision : constant Unbounded_String := Movies.History.Revision (Bars);
      Serial : Natural;
      procedure Fetch (Video : Videolib.Track_Id; Turns : Natural; Signature : Unbounded_String := Revision) is
      begin
         Bus.Request ((Id, To_Unbounded_String (Bars), 120_000_000, Signature, Video, Turns, others => <>));
         for I in 1 .. 500 loop
            R := Bus.Current;
            exit when R.Status /= Videolib.Would_Block;
            delay 0.005;
         end loop;
         Assert (R.Status /= Videolib.Would_Block, "preview timeout");
      end Fetch;
   begin
      Play.Open_File (Active, Bars, Code, Bounds => Movies.Media.Bounds, Time => Clock'Unchecked_Access);
      Assert (Code = Videolib.Ok, "open parallel playback");
      Play.Play (Active, Code);
      Assert (Code = Videolib.Ok, "start parallel playback");
      Play.Poll (Active, Current, Code);
      Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Current).Value = 0, "initial time");
      for I in 1 .. 100 loop
         Bus.Request (((1, Identity (I)), To_Unbounded_String (Bars), 120_000_000, others => <>));
      end loop;
      for I in 1 .. 500 loop
         R := Bus.Current;
         exit when R.Status /= Videolib.Would_Block;
         delay 0.01;
      end loop;
      Assert (R.Status = Videolib.Ok and R.Id.Generation = 100, "latest preview");
      Assert (R.Frame.Width in 1 .. 256 and R.Frame.Height in 1 .. 144, "bounded size");
      Assert (R.Actual.Known and R.Actual.Value = 120_000_000, "actual preview time");
      Assert (Guikit.Shared_Bytes.Length (R.Frame.Pixels) <= 256 * 144 * 4, "preview bytes");
      Fetch (1, 0);
      Assert (R.Status = Videolib.Ok and R.Frame.Width = 32, "explicit preview track");
      Serial := Guikit.Shared_Bytes.Serial (R.Frame.Pixels);
      Fetch (1, 0);
      Assert (R.Status = Videolib.Ok and Guikit.Shared_Bytes.Serial (R.Frame.Pixels) = Serial, "cached bytes");
      Fetch (1, 1);
      Assert (R.Status = Videolib.Ok and R.Frame.Width = 24 and R.Frame.Height = 32, "rotated preview");
      Fetch (1, 1, To_Unbounded_String ("expired"));
      Assert (R.Status = Videolib.Unreadable and R.Frame.Width = 0, "expired source");
      Fetch (1, 0);
      Fetch (999, 0);
      Assert (R.Status /= Videolib.Ok and R.Frame.Width = 0, "no wrong-track fallback");
      Play.Poll (Active, Current, Code);
      Assert (Code = Videolib.Would_Block, "preview never advances playback");
      Clock.Advance (40_000_000);
      Play.Poll (Active, Current, Code);
      Assert (Code = Videolib.Ok and then Videolib.Seeking.Frame_Time (Current).Value = 40_000_000,
              "no playback frame skipped by preview");
      Bus.Cancel (True);
      declare
         Box : P.Mailbox;
         Pending : P.Job;
         Done : Boolean;
      begin
         Box.Request ((Path => To_Unbounded_String (Bars), others => <>));
         Box.Take (Pending, Done);
         Assert (not Done, "preview claimed");
         Box.Cancel (True);
         Box.Publish (Pending, (Status => Videolib.Ok, others => <>));
         Assert (Videolib.Limits.Is_Cancelled (Pending.Token) and Box.Current.Status /= Videolib.Ok,
                 "late preview discarded after quit");
      end;
   exception
      when others =>  --  AQ: audited exception boundary, stop previews and propagate
         Bus.Cancel (True);
         raise;
   end Timeline_Preview;

   procedure Folder_Changes (T : in out Context) is
      pragma Unreferenced (T);
      package C renames Movies.Chooser;
      Queue : C.Mailbox;
      Name : Unbounded_String;
      Listing, Published : C.Listing;
      Done, Changed, Outputs : Boolean;
   begin
      Queue.Request (Root);
      Queue.Take (Name, Done, Outputs);
      Assert (not Done and not Outputs and Name = Root, "first folder");
      Queue.Request (Root & "generated");
      Assert (Queue.Cancelled, "older scan cancelled");
      Published.Folder := Name;
      Published.Rows.Append ("old");
      Queue.Publish (Published);
      Queue.Poll (Listing, Changed);
      Assert (not Changed and Listing.Rows.Is_Empty, "no stale rows");
      Queue.Take (Name, Done, Outputs);
      Assert (not Done and not Queue.Cancelled and Name = Root & "generated", "latest folder");
      C.Browse (Published, To_String (Name));
      Queue.Publish (Published);
      Queue.Poll (Listing, Changed);
      Assert (Changed and Listing.Rows.Contains ("y4m_bars_420_32x24.y4m"), "current rows");
      Queue.Poll (Listing, Changed);
      Assert (not Changed and not Listing.Rows.Is_Empty, "poll preserves rows");
      Queue.Request ("", Outputs => True);
      Queue.Take (Name, Done, Outputs);
      Assert (not Done and Outputs and Name = "", "device enumeration");
      Queue.Cancel (True);
      Queue.Request (Root);
      Queue.Take (Name, Done, Outputs);
      Assert (Done, "no scan after shutdown");
   end Folder_Changes;

   procedure Headless (T : in out Context) is
      pragma Unreferenced (T);
      use type Movies.GUI.Outcome;
   begin
      Assert (Movies.Localization.Text ("title") = "Movies", "load catalogue from test executable");
      Assert (Movies.GUI.Probe (Bars) = Movies.GUI.Pass, "headless submission and accessible controls");
   end Headless;

   procedure Lifecycle (T : in out Context) is separate;
   procedure Tabs (T : in out Context) is separate;

   procedure Navigation (T : in out Context) is separate;

   procedure Media_Limits (T : in out Context) is separate;

   procedure File_Boundary (T : in out Context) is
      pragma Unreferenced (T);
      package Sources renames Videolib.Sources;
      use type Hostkit.Fs.Delete_Tree_Outcome, Videolib.Byte;
      Folder : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-boundary");
      Original : constant String := Hostkit.Fs.Join (Folder, "source.y4m");
      Alias : constant String := Hostkit.Fs.Join (Folder, "alias.y4m");
      Held : Sources.Source;
      Status : Videolib.Status_Code;
      Data : Videolib.Byte_Array (1 .. 1);
      Bounds : constant Videolib.Limits.Limit_Set := Movies.Media.Bounds;
   begin
      Assert (Videolib.Limits.Tighten (Bounds, Videolib.Limits.Default_Limits).Regular_Only, "preserve restriction");
      Sources.Open_File (Held, Folder, Bounds, Status);
      Assert (Status = Videolib.Unreadable, "directory refused by decoder");
      Ada.Directories.Copy_File (Bars, Original);
      if Hostkit.Fs.Create_Link (Ada.Directories.Full_Name (Original), Alias) then
         Sources.Open_File (Held, Alias, Bounds, Status);
         Assert (Status = Videolib.Unreadable, "final link refused by decoder");
      else
         Ada.Text_IO.Put_Line ("SKIP symbolic link unavailable");
      end if;
      Sources.Open_File (Held, Original, Bounds, Status);
      Assert (Status = Videolib.Ok, "verified source");
      if Hostkit.Fs.Move_No_Replace (Original, Original & ".moved") then
         Ada.Directories.Copy_File (Root & "generated/gif_disposal_12x8.gif", Original);
      else
         Ada.Text_IO.Put_Line ("SKIP host prevents renaming an open file");
      end if;
      Sources.Read_Exact_At (Held, 0, Data, Status);
      Assert (Status = Videolib.Ok and Data (1) = Character'Pos ('Y'), "open source retains original content");
      Sources.Close (Held, Status);
      Assert (Status = Videolib.Ok, "close retained descriptor");
      Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
   end File_Boundary;

   procedure Desktop (T : in out Context) is separate;

   procedure Switch_Video (T : in out Context) is separate;

   procedure Track_Controls (T : in out Context) is separate;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("variable frame rate video switch", Switch_Video'Access));
      S.Add_Test (Caller.Create ("state and time", Transitions'Access));
      S.Add_Test (Caller.Create ("settings bounds", Preferences'Access));
      S.Add_Test (Caller.Create ("manual engine clock", Manual_Clock'Access));
      S.Add_Test (Caller.Create ("bounded commands", Mailbox'Access));
      S.Add_Test (Caller.Create ("real frame fixtures", Decode'Access));
      S.Add_Test (Caller.Create ("controller lifecycle", Lifecycle'Access));
      S.Add_Test (Caller.Create ("movie tabs", Tabs'Access));
      S.Add_Test (Caller.Create ("history and revision", Persistence'Access));
      S.Add_Test (Caller.Create ("cancelled open", Cancellation'Access));
      S.Add_Test (Caller.Create ("viewport geometry", Geometry'Access));
      S.Add_Test (Caller.Create ("seek pixel hashes", Seek_Pixels'Access));
      S.Add_Test (Caller.Create ("latest preview", Timeline_Preview'Access));
      S.Add_Test (Caller.Create ("navigation and resume", Navigation'Access));
      S.Add_Test (Caller.Create ("media limits and cue boundaries", Media_Limits'Access));
      S.Add_Test (Caller.Create ("retained regular file", File_Boundary'Access));
      S.Add_Test (Caller.Create ("track controls and preferences", Track_Controls'Access));
      S.Add_Test (Caller.Create ("desktop history", Desktop'Access));
      S.Add_Test (Caller.Create ("folder changes", Folder_Changes'Access));
      S.Add_Test (Caller.Create ("headless controls", Headless'Access));
      return S;
   end Suite;
   function Run is new AUnit.Run.Test_Runner_With_Status (Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   if Run (Reporter) /= AUnit.Success then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Movies_Tests;
