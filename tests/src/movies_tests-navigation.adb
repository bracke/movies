separate (Movies_Tests)
procedure Navigation (T : in out Context) is
   pragma Unreferenced (T);
   use type Hostkit.Fs.Delete_Tree_Outcome;
   Folder : aliased constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-navigation");
   Picker : Movies.Chooser.Listing;
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, Folder'Access, True);
   OK : Boolean;
   Offered : Queues.Vector;
   Changed, Forget, Accessed : Boolean;
   procedure Send (Kind : Action; Name : String := ""; Target : Videolib.Tick := 0) is
   begin
      Bus.Send ((Kind, Target, To_Unbounded_String (Name), True, Bus.Current.Status.Id, others => <>), OK);
      Assert (OK, Kind'Image);
   end Send;
   procedure Expect (State : Phase; Index : Natural; Generation : Identity := 0;
                     Error : Videolib.Status_Code := Videolib.Ok; Count : Natural := 1) is
   begin
      for I in 1 .. 500 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            if S.Index = Index and S.State = State and S.Id.Generation = Generation
              and S.Count = Count and S.Error = Error
            then
               return;
            end if;
         end;
         delay 0.005;
      end loop;
      Assert (False, State'Image & " expected, got " & Bus.Current.Status.State'Image &
              " " & Bus.Current.Status.Error'Image);
   end Expect;
begin
   Movies.Chooser.Browse (Picker, "https://example.invalid");
   Assert (Length (Picker.Folder) = 0, "remote folder");
   Movies.Chooser.Browse (Picker, Folder);
   Assert (Movies.Chooser.Resolve (Picker, "") = "", "no row selected");
   Assert (Movies.Chooser.Resolve (Picker, "file") = Hostkit.Fs.Join (Folder, "file"), "relative");
   Movies.Chooser.Browse (Picker, Folder & "/missing");
   Assert (Picker.Partial, "unreadable directory");
   declare
      Draft : Movies.Settings.Values;
   begin
      Movies.Settings.Set (Draft, Movies.Settings.Record_History, 1);
      Bus.Send ((Kind => Apply_Settings, Target => Save_Dialog, Prefs => Draft, others => <>), OK);
      Assert (OK, "settings consent");
      declare
         Status : Videolib.Status_Code;
      begin
         select
            Bus.Saved_Settings (Status);
            Assert (Status = Videolib.Ok, "privacy save acknowledgement");
         or
            delay 5.0;
            Assert (False, "missing settings acknowledgement");
         end select;
      end;
   end;
   declare
      Draft : Movies.Settings.Values;
   begin
      Movies.Settings.Set (Draft, Movies.Settings.Autoplay, 0);
      Movies.Settings.Set (Draft, Movies.Settings.Default_Repeat, 1);
      Movies.Settings.Set (Draft, Movies.Settings.Default_Rotation, 2);
      Movies.Settings.Set (Draft, Movies.Settings.Default_Speed, 8);
      Bus.Send ((Kind => Apply_Settings, Prefs => Draft, others => <>), OK);
      Assert (OK, "configure opening");
      Bus.Send ((Kind => Queue_Add, Path => To_Unbounded_String (Bars), Start_Paused => False, others => <>), OK);
      Assert (OK, "open with autoplay disabled");
      Expect (Ready, 1);
      Bus.Take_Offer (Offered, Changed, Forget, Accessed);
      Assert (Changed and Accessed and not Forget and Offered.Last_Index = 1, "new taskbar movie");
      Assert (Offered.First_Element.Path = Ada.Directories.Full_Name (Bars), "absolute desktop path");
      declare
         Other : constant String := Ada.Directories.Containing_Directory (Ada.Directories.Full_Name (Bars)) &
           Hostkit.Fs.Separator & "price % 10.mkv";
         Menu : Hostkit.App_Tasks.Task_Vectors.Vector;
         package Bar renames Movies.Taskbar;
         Local, KDE : Bar.Menu;
         Delta_Menu : Bar.Update;
      begin
         Offered.Append (Queue_Item'(1, To_Unbounded_String (Other)));
         Offered.Append (Queue_Item'(2, To_Unbounded_String ("https://example.invalid")));
         Delta_Menu := Bar.Prepare (Local, Offered, False, False, True);
         Menu := Delta_Menu.Recent;
         Assert (Delta_Menu.Replace and Delta_Menu.Movie.Is_Empty, "desktop actions only");
         Delta_Menu := Bar.Prepare (Local, Offered, False, False, False);
         Assert (not Delta_Menu.Replace, "no menu churn on position save");
         Delta_Menu := Bar.Prepare (KDE, Offered, True, False, False);
         Assert (Delta_Menu.Movie.Is_Empty and Delta_Menu.Recent.Is_Empty, "no replay on startup");
         Delta_Menu := Bar.Prepare (KDE, Offered, True, False, True);
         Assert (Delta_Menu.Movie (6) = "string:movies" and Delta_Menu.Movie (8) =
                   "string:" & Ada.Directories.Full_Name (Bars), "KDE movie access");
         Assert (Delta_Menu.Folder (8) =
                   "string:" & Ada.Directories.Containing_Directory (Ada.Directories.Full_Name (Bars)),
                 "KDE place access");
         Delta_Menu := Bar.Prepare (KDE, Queues.Empty_Vector, True, True, False);
         Assert (Delta_Menu.Clear (2) = "--print-reply", "await Activity Manager confirmation");
         Assert (Delta_Menu.Clear (6) = "string::any" and Delta_Menu.Clear (7) = "string:movies" and
                   Delta_Menu.Clear (8) = "string:*" and Delta_Menu.Movie.Is_Empty, "clear only Movies");
         Delta_Menu := Bar.Prepare (Local, Queues.Empty_Vector, False, True, False);
         Assert (Delta_Menu.Replace and Delta_Menu.Recent.Is_Empty, "clear desktop actions");
         Assert (Menu.Last_Index = 3, "one containing folder for two movies");
         Assert (Menu (2).Description = Ada.Directories.Containing_Directory (Ada.Directories.Full_Name (Bars)),
                 "folder target");
         Assert (Menu (3).Arguments.First_Element = "--" and Menu (3).Arguments.Last_Element = Other,
                 "one literal path after option terminator");
      end;
      Assert (Bus.Current.Status.Mode = Repeat_Item, "repeat on open");
      Assert (Bus.Current.Status.Speed = 16 and Bus.Current.Status.Turns = 2, "speed and rotation on open");
      Send (Rotate);
      Send (Rotate);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.Turns = 0;
         delay 0.002;
      end loop;
      Assert (Bus.Current.Status.Turns = 0, "restore orientation");
      Send (Apply_Settings);
   end;
   Assert (Bus.Current.Status.Remember, "opt in");
   for I in 1 .. 4 loop
      Send (Rotate);
      for J in 1 .. 500 loop
         exit when Bus.Current.Status.Turns = I mod 4;
         delay 0.005;
      end loop;
      Assert (Bus.Current.Frame.Width = (if I mod 2 = 0 then 32 else 24), "rotated display");
   end loop;
   Send (Step_Forward);
   Expect (Ready, 1, 1);
   Assert (Bus.Current.Status.Position.Value = 40_000_000, "prepared next");
   Send (Step_Backward);
   Expect (Ready, 1, 2);
   Send (Seek_To);
   Expect (Ready, 1, 3);
   Send (Play);
   Expect (Playing, 1, 3);
   Send (Pause);
   Expect (Paused, 1, 4);
   Send (Open_Subtitle, Bars);
   Expect (Paused, 1, 4, Videolib.Unsupported_Feature);
   Send (Open_Subtitle, "missing.vtt");
   Expect (Paused, 1, 4, Videolib.Unreadable);
   declare
      File : Ada.Text_IO.File_Type;
      Subtitle : constant String := Folder & "/test.vtt";
   begin
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Subtitle);
      Ada.Text_IO.Put_Line (File, "WEBVTT" & ASCII.LF & ASCII.LF & "00:00:00.000 --> 00:00:01.000");
      Ada.Text_IO.Put_Line (File, "Caption");
      Ada.Text_IO.Close (File);
      Send (Open_Subtitle, Subtitle);
      Expect (Paused, 1, 4);
      Assert (Bus.Current.Status.Captions, "VTT captions");
   end;
   Send (Play);
   Expect (Playing, 1, 5);
   Send (Stop);
   Expect (Stopped, 1, 6);
   Send (Queue_Remove);
   Expect (Empty, 0, Count => 0);
   Assert (not Bus.Recent.Is_Empty, "recent picker populated");
   Send (Open_Recent, "stale", Target => 1);
   Expect (Empty, 0, Error => Videolib.Invalid_Argument, Count => 0);
   Send (Open_Recent, To_String (Bus.Recent.First_Element.Path), Target => 1);
   Expect (Ready, 1);
   Send (Queue_Add, "missing.avi");
   Expect (Ready, 1, Error => Videolib.Unreadable);
   Send (Queue_Add, Ada.Directories.Full_Name (Bars));
   Expect (Ready, 1, Count => 2);
   declare
      Rows : constant Queues.Vector := Bus.Queue;
      First : constant Identity := Rows (1).Id;
      Second : constant Identity := Rows (2).Id;
   begin
      Assert (First /= Second and Rows (1).Path = Rows (2).Path, "duplicate paths have distinct IDs");
      Send (Move_Down);
      Expect (Ready, 2, Count => 2);
      Assert (Bus.Current.Status.Occurrence = First, "reorder preserves active ID");
      Send (Select_Item, Target => Videolib.Tick (Second));
      Expect (Ready, 1, Count => 2);
      Assert (Bus.Current.Status.Occurrence = Second, "selection follows ID after reorder");
      Send (Select_Item, Target => Videolib.Tick'Last);
      Expect (Ready, 1, Error => Videolib.Invalid_Argument, Count => 2);
      Assert (Bus.Current.Status.Occurrence = Second, "stale ID leaves queue intact");
   end;
   Send (Next_Item);
   Expect (Ready, 2, Count => 2);
   Send (Previous_Item);
   Expect (Ready, 1, Count => 2);
   Send (Play);
   Expect (Playing, 2, Count => 2);
   Expect (Ended, 2, Count => 2);
   declare
      Inactive : constant Videolib.Tick := Videolib.Tick (Bus.Queue.First_Element.Id);
      Active : constant Identity := Bus.Current.Status.Occurrence;
   begin
      Send (Move_Down, Target => Inactive);
      Expect (Ended, 1, Count => 2);
      Assert (Bus.Current.Status.Occurrence = Active, "moving neighbor keeps current item");
      Send (Move_Up, Target => Inactive);
      Expect (Ended, 2, Count => 2);
      Send (Queue_Remove, Target => Inactive);
      Expect (Ended, 1);
      Assert (Bus.Current.Status.Occurrence = Active, "removing neighbor keeps current item");
      Send (Queue_Remove, Target => Inactive);
      Expect (Ended, 1, Error => Videolib.Invalid_Argument);
      Send (Queue_Add, Bars);
      Expect (Ended, 1, Count => 2);
      Send (Queue_Remove, Target => Videolib.Tick (Active));
      Expect (Ready, 1);
      Assert (Bus.Current.Status.Occurrence /= Active and Ada.Directories.Exists (Bars), "safe active removal");
   end;
   declare
      Broken : constant String := Folder & "/broken.y4m";
      Bad_File : Ada.Text_IO.File_Type;
      Failed_Id : Stamp;
   begin
      Ada.Text_IO.Create (Bad_File, Ada.Text_IO.Out_File, Broken);
      Ada.Text_IO.Put_Line (Bad_File, "not video");
      Ada.Text_IO.Close (Bad_File);
      Send (Queue_Add, Broken);
      Expect (Ready, 1, Count => 2);
      Send (Set_Repeat);
      Send (Set_Repeat);
      Send (Play);
      Expect (Playing, 1, Count => 2);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.State = Ended and then Bus.Current.Status.Error /= Videolib.Ok;
         delay 0.005;
      end loop;
      Failed_Id := Bus.Current.Status.Id;
      delay 0.050;
      Assert (Bus.Current.Status.State = Ended and Bus.Current.Status.Error /= Videolib.Ok and
              Bus.Current.Status.Index = 1 and Bus.Current.Status.Id = Failed_Id and
              Bus.Current.Status.Mode = Repeat_Queue, "malformed next item stops repeat");
      Ada.Directories.Delete_File (Broken);
      Send (Next_Item);
      Expect (Ended, 1, Error => Videolib.Unreadable, Count => 2);
      Send (Queue_Remove);
      Expect (Ended, 1, Error => Videolib.Unreadable, Count => 2);
   end;
   declare
      Draft : Movies.Settings.Values := Bus.Current.Status.Prefs;
   begin
      Movies.Settings.Set (Draft, Movies.Settings.Record_History, 1);
      Movies.Settings.Set (Draft, Movies.Settings.Clear_On_Save, 1);
      Bus.Send ((Kind => Apply_Settings, Target => Save_Dialog, Prefs => Draft, others => <>), OK);
      Assert (OK, "settings clear");
   end;
   Send (Close_Media);
   Expect (Empty, 0, Count => 0);
   Assert (Bus.Recent.Is_Empty, "recent picker cleared");
   Bus.Take_Offer (Offered, Changed, Forget, Accessed);
   Assert (Changed and Forget and not Accessed and Offered.Is_Empty, "clear also removes desktop history");
   Send (Open_Recent);
   for I in 1 .. 500 loop
      exit when Bus.Current.Status.State = Failed;
      delay 0.005;
   end loop;
   Assert (Bus.Current.Status.Error = Videolib.Unreadable, "recent cleared");
   --  Reopen a known bookmark without autoplay. A pending bookmark must obey subsequent privacy changes.
   for Scenario in 1 .. 4 loop
      Send (Open_Files, Bars);
      Expect (Ready, 1);
      Send (Play);
      Expect (Playing, 1);
      Send (Pause);
      Expect (Paused, 1, 1);
      declare
         Burst : constant Command :=
           (Kind => Seek_By, Target => 40_000_000, Source => Bus.Current.Status.Id, others => <>);
      begin
         Send (Seek_To);
         Expect (Paused, 1, 2);
         for J in 1 .. 2 loop
            Bus.Send (Burst, OK);
            Assert (OK, "relative seek accepted");
         end loop;
         Expect (Paused, 1, 4);
         Assert (Bus.Current.Status.Position.Value = 80_000_000, "both relative seeks applied");
      end;
      Send (Close_Media);
      Expect (Empty, 0, Count => 0);
      Send (Open_Files, Bars);
      Expect (Ready, 1);
      case Scenario is
         when 1 => null;
         when 2 => Send (Clear_History);
         when 3 => Send (Toggle_History);
         when 4 =>
            Send (Step_Forward);
            Expect (Ready, 1, 1);
            Send (Clear_History);
      end case;
      Send (Play);
      Expect (Playing, 1, (if Scenario = 4 then 1 else 0));
      declare
         Requested : constant Movies.Commands.Time := Bus.Current.Status.Requested;
      begin
         Assert ((case Scenario is
                    when 1 => Requested.Known and Requested.Value = 80_000_000,
                    when 4 => Requested.Known and Requested.Value = 40_000_000,
                    when others => not Requested.Known), "resume consent and explicit still navigation");
      end;
      Send (Close_Media);
      Expect (Empty, 0, Count => 0);
      if Scenario = 3 then
         Send (Toggle_History);
      end if;
   end loop;
   declare
      Temp : constant String := Folder & "/replaced.y4m";
   begin
      Ada.Directories.Copy_File (Bars, Temp);
      Send (Open_Files, Temp);
      Expect (Ready, 1);
      Ada.Directories.Delete_File (Temp);
      Send (Step_Forward);
      Expect (Ready, 1, Error => Videolib.Unreadable);
      Ada.Directories.Copy_File (Root & "generated/gif_disposal_12x8.gif", Temp);
      Send (Play);
      for I in 1 .. 500 loop
         exit when Bus.Current.Status.State = Failed;
         delay 0.005;
      end loop;
      Assert (Bus.Current.Status.State = Failed, "replacement rejected before playback");
   end;
   Bus.Send ((Kind => Apply_Settings, Target => Save_Dialog, others => <>), OK);
   Assert (OK, "disable via settings");
   for I in 1 .. 500 loop
      exit when not Bus.Current.Status.Remember;
      delay 0.002;
   end loop;
   Assert (not Bus.Current.Status.Remember and Bus.Recent.Is_Empty, "opt out");
   Send (Quit);
   while not Worker'Terminated loop
      delay 0.005;
   end loop;
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Bus.Send ((Kind => Quit, others => <>), OK);
      raise;
end Navigation;
