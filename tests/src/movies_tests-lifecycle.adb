separate (Movies_Tests)
procedure Lifecycle (T : in out Context) is
   pragma Unreferenced (T);
   use type Hostkit.Fs.Delete_Tree_Outcome, Imagelib.Format;
   Folder : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-test");
   Shot : constant String := Hostkit.Fs.Join (Folder, "frame.png");
   Caption : constant String := Hostkit.Fs.Join (Folder, "text.srt");
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, null, False);
   OK : Boolean;
   procedure Send (Kind : Action; Name : String := "") is
   begin
      Bus.Send ((Kind, 0, To_Unbounded_String (Name), True, Bus.Current.Status.Id, others => <>), OK);
   end Send;
   procedure Wait_For (State : Phase; Count : Natural; Error : Boolean := False) is
   begin
      for I in 1 .. 500 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            if S.State = State and S.Count = Count and (S.Error /= Videolib.Ok) = Error then
               return;
            end if;
         end;
         delay 0.01;
      end loop;
      Assert (False, "waiting for " & State'Image & " got " & Bus.Current.Status.State'Image);
   end Wait_For;
   procedure Wait_Position (Generation : Identity; Expected : Videolib.Tick) is
   begin
      for I in 1 .. 500 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            exit when S.Error /= Videolib.Ok;
            if S.Id.Generation >= Generation and S.State = Paused and S.Position.Known then
               Assert (S.Position.Value = Expected, "observed position" & S.Position.Value'Image);
               return;
            end if;
         end;
         delay 0.01;
      end loop;
      Assert (False, "position missing " & Bus.Current.Status.Error'Image);
   end Wait_Position;
begin
   Assert (Folder /= "", "temporary output directory");
   Send (Open_Files, Bars);
   Wait_For (Ready, 1);
   Send (Open_Files, "alire.toml");
   Wait_For (Ready, 1, True);
   Assert (Bus.Current.Status.Has_Frame, "rollback");
   Send (Queue_Add, Bars);
   Wait_For (Ready, 2);
   Send (Play);
   Wait_For (Playing, 2);
   Send (Pause);
   Wait_For (Paused, 2);
   declare
      Old : constant View := Bus.Current;
      Save : constant Command :=
        (Kind => Save_Screenshot, Source => Old.Status.Id, Path => To_Unbounded_String (Shot), others => <>);
   begin
      Send (Seek_To);
      Wait_Position (2, 0);
      Bus.Capture (Save, Old.Clean, OK);
      Assert (not OK, "reject screenshot after seek");
   end;
   Send (Step_Forward);
   Wait_Position (3, 40_000_000);
   Send (Step_Backward);
   Wait_Position (4, 0);
   Bus.Send ((Kind => Set_Rate, Target => 6, Source => Bus.Current.Status.Id, others => <>), OK);
   Wait_Position (5, 0);
   Assert (Bus.Current.Status.Speed = 6, "rate acknowledged");
   declare
      Text : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (Text, Ada.Text_IO.Out_File, Caption);
      Ada.Text_IO.Put_Line (Text, "1");
      Ada.Text_IO.Put_Line (Text, "00:00:00,000 --> 00:00:00,040");
      Ada.Text_IO.Put_Line (Text, "Hello");
      Ada.Text_IO.New_Line (Text);
      Ada.Text_IO.Put_Line (Text, "2");
      Ada.Text_IO.Put_Line (Text, "00:00:00,000 --> 00:00:00,040");
      Ada.Text_IO.Put_Line (Text, "Hej שלום");
      Ada.Text_IO.Close (Text);
   end;
   Send (Open_Subtitle, Caption & ".vtt");
   Wait_For (Paused, 2, True);
   Send (Open_Subtitle, Caption);
   for I in 1 .. 500 loop
      exit when Bus.Current.Status.Captions;
      delay 0.01;
   end loop;
   Assert (Bus.Current.Status.Captions, "external cues");
   for Visible in Boolean loop
      Send (Subtitles);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.Captions = Visible;
         delay 0.01;
      end loop;
      Assert ((Bus.Current.Status.Captions = Visible) and Bus.Current.Status.External_Captions,
              "external script retained while hidden");
   end loop;
   Assert (To_String (Bus.Current.Status.Cue) = "Hello" & ASCII.LF & "Hej שלום", "overlapping cues");
   Send (Step_Forward);
   Wait_Position (6, 40_000_000);
   declare
      use type Guikit.Shared_Bytes.Bytes;
      At_End : constant View := Bus.Current;
   begin
      Assert (Length (At_End.Status.Cue) = 0, "expired text cleared");
      Assert (At_End.Status.Captions and At_End.Frame.Pixels = At_End.Clean.Pixels, "cue end exclusive");
   end;
   Send (Step_Backward);
   Wait_Position (7, 0);
   Assert (To_String (Bus.Current.Status.Cue) = "Hello" & ASCII.LF & "Hej שלום", "restored cues");
   declare
      use type Videolib.Byte_Count;
      S : constant Snapshot := Bus.Current.Status;
   begin
      Assert (S.Size_Known and S.Source_Bytes > 0, "source size");
      Assert (S.Metrics.Peak >= S.Metrics.Live and S.Metrics.Peak > 0, "engine accounting");
   end;
   declare
      use type Guikit.Shared_Bytes.Bytes, Imagelib.Outcome;
      File : constant String := Hostkit.Fs.Join (Folder, "with-text.png");
      Visible : View := Bus.Current;
      Save : constant Command :=
        (Kind => Save_Screenshot, Source => Visible.Status.Id, Path => To_Unbounded_String (File), others => <>);
      Image : Imagelib.Image;
      Status : Imagelib.Outcome;
      Test_Bus : Channel;
      Request : Command;
   begin
      Assert (Screenshot (Visible).Pixels = Visible.Clean.Pixels, "captions omitted by default");
      Assert (Visible.Frame.Pixels /= Visible.Clean.Pixels, "cue changed pixels");
      Assert (Visible.Frame.Height >= 540 and Visible.Clean.Height = 24, "caption raster resolution");
      Movies.Settings.Set (Visible.Status.Prefs, Movies.Settings.Capture_Captions, 1);
      Assert (Screenshot (Visible).Pixels = Visible.Frame.Pixels, "choose visible pixels");
      Test_Bus.Publish (Visible);
      Test_Bus.Send (Save, OK);
      Assert (not OK, "reject unpaired screenshot command");
      Test_Bus.Capture ((Save with delta Source => (0, 0)), Screenshot (Visible), OK);
      Assert (not OK, "reject stale session");
      Test_Bus.Capture (Save, Screenshot (Visible), OK);
      Assert (OK, "first screenshot accepted");
      Test_Bus.Capture (Save, Screenshot (Visible), OK);
      Assert (not OK, "one screenshot at a time");
      Test_Bus.Take (Request, OK);
      Assert (OK and Request.Kind = Save_Screenshot, "capture ordering");
      Test_Bus.Release_Frame (False);
      Test_Bus.Poll_Export (Visible.Status);
      Assert (not Visible.Status.Exporting and not Ada.Directories.Exists (File), "cancel before encoding");
      for Phase in 1 .. 3 loop
         declare
            Pending : Channel;
            Frozen : Movies.Media.Picture;
            Destination, Expected : Unbounded_String;
            Done : Boolean;
         begin
            Pending.Publish (Visible);
            Pending.Capture (Save, Screenshot (Visible), OK);
            Assert (OK, "queued screenshot");
            if Phase > 1 then
               Pending.Take (Request, OK);
               Assert (OK and Request.Kind = Save_Screenshot, "export claimed");
            end if;
            if Phase = 3 then
               Pending.Release_Frame (True);
            end if;
            Pending.Send ((Kind => Quit, others => <>), OK);
            if Phase = 2 then
               Pending.Release_Frame (True);
            end if;
            Pending.Next_Export (Frozen, Destination, Expected, Done);
            if Phase = 3 then
               Assert (not Done and Frozen.Pixels = Visible.Frame.Pixels and Destination = File,
                       "already released export drains");
               Pending.Complete_Export (Videolib.Ok);
               Pending.Next_Export (Frozen, Destination, Expected, Done);
            end if;
            Assert (Done and Frozen.Width = 0 and Destination = "", "shutdown releases retained data");
         end;
      end loop;
      Bus.Capture (Save, Screenshot (Visible), OK);
      Assert (OK, "export visible captions");
      for I in 1 .. 500 loop
         exit when Ada.Directories.Exists (File) and then not Bus.Current.Status.Exporting;
         delay 0.01;
      end loop;
      Imagelib.Decode_File (File, Image, Status);
      Assert (Status = Imagelib.Decoded and then Movies.Media.Share (Image).Pixels = Visible.Frame.Pixels,
              "PNG matches displayed overlay");
   end;
   Send (Subtitles);
   declare
      Current : constant View := Bus.Current;
      package IO renames Ada.Streams.Stream_IO;
      File : IO.File_Type;
      Bytes : Imagelib.Byte_Array (1 .. 8);
      Last : Ada.Streams.Stream_Element_Offset;
      Save : constant Command :=
        (Kind => Save_Screenshot, Source => Current.Status.Id, Path => To_Unbounded_String (Shot), others => <>);
   begin
      Bus.Capture (Save, Current.Clean, OK);
      Assert (OK, "capture");
      Send (Move_Down);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.Index = 2 and then not Bus.Current.Status.Exporting;
         delay 0.01;
      end loop;
      Assert (Bus.Current.Status.Index = 2, "reorder duplicate");
      IO.Open (File, IO.In_File, Shot);
      IO.Read (File, Bytes, Last);
      IO.Close (File);
      Assert (Imagelib.Detect (Bytes) = Imagelib.PNG, "PNG signature");
      declare
         use type Imagelib.Outcome, Guikit.Shared_Bytes.Bytes;
         Image : Imagelib.Image;
         Status : Imagelib.Outcome;
      begin
         Imagelib.Decode_File (Shot, Image, Status);
         Assert (Status = Imagelib.Decoded, "decode exported PNG");
         Assert (Image.Width = Current.Clean.Width and Image.Height = Current.Clean.Height, "PNG dimensions");
         Assert (Movies.Media.Share (Image).Pixels = Current.Clean.Pixels, "PNG matches captured pixels");
      end;
      declare
         Approved : constant Unbounded_String := Movies.Media.PNG_Revision (Shot);
      begin
         Bus.Capture (Save, Current.Clean, OK, Approved);
         Assert (OK, "confirmed screenshot queued");
         for I in 1 .. 500 loop
            exit when not Bus.Current.Status.Exporting and then Movies.Media.PNG_Revision (Shot) /= Approved
              and then not Ada.Directories.Exists (Shot & ".movies-save-1");
            delay 0.01;
         end loop;
         Assert (Length (Movies.Media.PNG_Revision (Shot)) > 0 and then Movies.Media.PNG_Revision (Shot) /= Approved,
                 "worker used the confirmed destination revision");
      end;
      Bus.Capture (Save, Current.Clean, OK);
      Assert (OK, "subsequent export queued without confirmation");
      Wait_For (Paused, 2, True);
      Assert (Bus.Current.Status.Error = Videolib.Io_Error, "exclusive create");
      Assert (not Ada.Directories.Exists (Shot & ".movies-save-1"), "failed move cleaned up");
      declare
         use type Guikit.Shared_Bytes.Bytes, Imagelib.Outcome;
         Alias : constant String := Shot & ".alias";
         Image : Imagelib.Image;
         Status : Imagelib.Outcome;
      begin
         Imagelib.Decode_File (Shot, Image, Status);
         Assert (Status = Imagelib.Decoded and then Movies.Media.Share (Image).Pixels = Current.Clean.Pixels,
                 "existing PNG unchanged");
         Assert (Hostkit.Fs.Create_Hard_Link (Shot, Alias), "hard link fixture");
         Assert (Movies.Media.Save (Alias, Image) = Videolib.Io_Error, "no alias overwrite");
         declare
            Expected : constant Unbounded_String := Movies.Media.PNG_Revision (Shot);
            Link : constant String := Shot & ".link";
         begin
            Assert (Length (Expected) > 0, "eligible PNG");
            Assert (Length (Movies.Media.PNG_Revision (Bars)) = 0, "video cannot be confirmed");
            if Hostkit.Fs.Create_Link (Ada.Directories.Full_Name (Shot), Link) then
               Assert (Length (Movies.Media.PNG_Revision (Link)) = 0, "no link confirmation");
               Assert (Movies.Media.Save (Link, Image, Expected) = Videolib.Io_Error, "reject linked destination");
            end if;
            Assert (Movies.Media.Save (Shot, Image, Expected & "x") = Videolib.Io_Error, "stale confirmation");
            Assert (Movies.Media.PNG_Revision (Shot) = Expected, "stale request leaves original intact");
            Image := Imagelib.Scale (Image, 16, 12);
            Assert (Movies.Media.Save (Shot, Image, Expected) = Videolib.Ok, "guarded PNG replacement");
            Assert (Movies.Media.PNG_Revision (Shot) /= Expected, "replacement has a new identity");
            Assert (Movies.Media.Save (Shot, Image, Expected) = Videolib.Io_Error, "reject reused confirmation");
            Imagelib.Decode_File (Shot, Image, Status);
            Assert (Status = Imagelib.Decoded and Image.Width = 16 and Image.Height = 12, "new pixels published");
            Imagelib.Decode_File (Alias, Image, Status);
            Assert (Status = Imagelib.Decoded and then Movies.Media.Share (Image).Pixels = Current.Clean.Pixels,
                    "prior hard link retained");
         end;
         Assert (Movies.Media.Save (Folder & "/missing/file.png", Image) = Videolib.Io_Error, "missing folder");
      end;
   end;
   declare
      Faster : constant Command := (Kind => Adjust_Rate, Target => 1, Source => Bus.Current.Status.Id, others => <>);
   begin
      Bus.Send (Faster, OK);
      Bus.Send (Faster, OK);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.Speed = 16;
         delay 0.01;
      end loop;
      Assert (Bus.Current.Status.Speed = 16, "queued speed increments from 6 to 8 to 16");
   end;
   Send (Move_Up);
   Send (Set_Repeat);
   for I in 1 .. 500 loop
      exit when Bus.Current.Status.Mode = Repeat_Item;
      delay 0.01;
   end loop;
   Assert (Bus.Current.Status.Index = 1 and Bus.Current.Status.Mode = Repeat_Item, "repeat mode");
   declare
      Previous : constant Snapshot := Bus.Current.Status;
   begin
      Send (Step_Forward);
      Wait_Position (Previous.Id.Generation + 1, 40_000_000);
      declare
         Other : aliased Channel;
         Receiver : Controller (Other'Access, null, False);
      begin
         Bus.Send ((Kind => Export_Tab, Target => 1, Path => To_Unbounded_String ("tabs"),
                    Source => Bus.Current.Status.Id, others => <>), OK);
         for I in 1 .. 500 loop
            exit when Length (Bus.Current.Parcel) > 0;
            delay 0.002;
         end loop;
         Other.Send ((Kind => Import_Tab, Path => Bus.Current.Parcel, others => <>), OK);
         for I in 1 .. 500 loop
            exit when Other.Current.Receipt = "tabs";
            delay 0.002;
         end loop;
         Assert (Other.Current.Receipt = "tabs" and Other.Current.Status.External_Captions, "transfer captions");
         Other.Send ((Kind => Quit, others => <>), OK);
      exception
         when others =>  --  AQ: audited exception boundary, join peer before propagating
            Other.Send ((Kind => Quit, others => <>), OK);
            raise;
      end;
      Send (New_Tab);
      Wait_For (Empty, 0);
      Assert (Bus.Current.Status.Tabs.Active = 2 and Bus.Queue.Is_Empty, "independent empty queue");
      Send (Open_Files, Bars);
      Wait_For (Ready, 1);
      Assert (Bus.Current.Status.Occurrence /= Previous.Occurrence, "same path in independent tabs");
      Send (Close_Tab);
      Wait_For (Ready, 2);
      declare
         S : constant Snapshot := Bus.Current.Status;
      begin
         Assert (S.Position.Known and S.Position.Value = 40_000_000 and S.Has_Frame, "restore paused position");
         Assert (S.Mode = Repeat_Item and S.Speed = 16 and S.External_Captions, "restore tab preferences");
         Assert (S.Occurrence = Previous.Occurrence and S.Id.Session /= Previous.Id.Session, "fresh tab session");
         Assert (not Enabled (S, (Kind => Play, Source => Previous.Id, others => <>)), "reject stale playback");
      end;
      Send (Play);
      Wait_For (Playing, 2);
      Send (Pause);
      Wait_For (Paused, 2);
   end;
   Send (Queue_Remove);
   Wait_For (Ready, 1);
   Send (Play);
   Wait_For (Playing, 1);
   Send (Stop);
   Wait_For (Stopped, 1);
   Send (Close_Media);
   Wait_For (Empty, 0);
   Send (Quit);
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Send (Quit);
      raise;
end Lifecycle;
