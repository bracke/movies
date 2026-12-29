separate (Movies_Tests)
procedure Tabs (T : in out Context) is
   pragma Unreferenced (T);
   use type Hostkit.Fs.Delete_Tree_Outcome;
   Folder : aliased constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-tabs");
   Parcel : Unbounded_String;
   Draft : Movies.Settings.Values;
   procedure Secondary (Restore : Boolean) is
      Bus : aliased Channel;
      Worker : Controller (Bus'Access, Folder'Access, True);
      OK : Boolean;
      Initial : View;
   begin
      Bus.Initialized (Initial);
      Bus.Send ((Kind => (if Restore then Restore_Session else Open_Files), Origin => 2,
                 Path => To_Unbounded_String (Bars), Start_Paused => True, others => <>), OK);
      for Attempt in 1 .. 1_000 loop
         exit when Bus.Current.Status.State = Ready;
         delay 0.002;
      end loop;
      Bus.Send ((Kind => Quit, Origin => 2, others => <>), OK);
      Assert (OK and then Bus.Current.Status.State = Ready and then not Initial.Status.Remember,
              "secondary window restores paused without recent writer");
   end Secondary;
   procedure Round (Stage : Positive) is
      Bus : aliased Channel;
      Worker : Controller (Bus'Access, Folder'Access, True);
      OK : Boolean;
      procedure Send (Kind : Action; Value : Videolib.Tick := 0; Path : String := ""; Origin : Natural := 0) is
      begin
         Bus.Send ((Kind, Value, To_Unbounded_String (Path), True, Bus.Current.Status.Id, Draft, Origin), OK);
         Assert (OK, Kind'Image);
      end Send;
      procedure Await (Count, Active, Items : Natural; State : Phase := Ready) is
      begin
         for Attempt in 1 .. 1_000 loop
            declare
               S : constant Snapshot := Bus.Current.Status;
            begin
               if S.Tabs.Active = Active and S.Tabs.Count = Count and S.Count = Items and S.State = State then
                  return;
               end if;
            end;
            delay 0.002;
         end loop;
         Assert (False, "tab state" & Stage'Image & Active'Image & Bus.Current.Status.Error'Image);
      end Await;
      procedure Reject (Body_Text : String) is
      begin
         if Bus.Current.Status.Error /= Videolib.Ok then
            Send (Restore_Session);
         end if;
         for I in 1 .. 500 loop
            exit when Bus.Current.Status.Error = Videolib.Ok;
            delay 0.002;
         end loop;
         Send (Import_Tab, Path => "12" & ASCII.LF & Body_Text);
         for I in 1 .. 500 loop
            exit when Bus.Current.Status.Error = Videolib.Unreadable;
            delay 0.002;
         end loop;
         Assert (Bus.Current.Status.Error = Videolib.Unreadable and Bus.Current.Status.State = Empty
                 and Length (Bus.Current.Receipt) = 0, "reject malformed tab" & Body_Text'Length'Image);
      end Reject;
   begin
      if Stage = 1 then
         Send (Apply_Settings, Save_Dialog);
         declare
            Status : Videolib.Status_Code;
         begin
            Bus.Saved_Settings (Status);
            Assert (Status = Videolib.Ok, "session consent");
         end;
         Secondary (False);
         Assert (Length (Movies.History.Read_Window (Folder, 2)) > 0, "secondary window persisted");
         Secondary (True);
         Send (Open_Files, Path => Bars);
         Send (Queue_Add, Path => Bars);
         Await (1, 1, 2);
         Send (Step_Forward);
         for I in 1 .. 500 loop
            exit when Bus.Current.Status.Position.Value = 40_000_000;
            delay 0.002;
         end loop;
         Send (Open_Tab, Path => Bars);
         Await (2, 2, 1);
         Send (Reorder_Tab, 1, Origin => 2);
         Await (2, 1, 1);
         Send (Reorder_Tab, 2, Origin => 1);
         Await (2, 2, 1);
         Send (Export_Tab, 1, "1234");
         for I in 1 .. 500 loop
            Parcel := Bus.Current.Parcel;
            exit when Length (Parcel) > 0;
            delay 0.002;
         end loop;
         Assert (Length (Parcel) > 0, "parked tab exported");
         Send (Finish_Move, 1, "1234");
         Await (1, 1, 1);
         Send (Import_Tab, Path => To_String (Parcel), Origin => 1);
         Await (2, 1, 2);
         Send (Reorder_Tab, 2, Origin => 1);
         Await (2, 2, 2);
         Assert (Bus.Current.Receipt = "1234", "transfer ack");
         Send (New_Tab);
         Await (3, 3, 0, Empty);
         Send (Reorder_Tab, 2, Origin => 3);
         Await (3, 2, 0, Empty);
         Send (Close_Tab);
         Await (2, 2, 2);
      elsif Stage = 2 then
         Send (Restore_Session);
         Await (2, 2, 2);
         Assert (Bus.Current.Status.Position.Value = 40_000_000, "session position");
         Assert (Bus.Current.Status.Tabs.Reopen, "session closed tabs");
         Send (Select_Tab, 1);
         Await (2, 1, 1);
         Send (Reopen_Tab);
         Await (3, 2, 0, Empty);
         Send (Close_Others, 1);
         Await (1, 1, 1);
         declare
            Peer : Movies.History.Store;
         begin
            Movies.History.Initialize (Peer, Folder);
            Assert (Movies.History.Joined (Peer), "window joined before clear");
            Send (Clear_History);
            for I in 1 .. 500 loop
               exit when not Bus.Current.Status.Tabs.Reopen;
               delay 0.002;
            end loop;
            Assert (not Bus.Current.Status.Tabs.Reopen, "forget closed tabs");
            Assert (Movies.History.Save_Window (Peer, Folder, 2, Parcel), "discard obsolete save");
            Assert (Length (Movies.History.Read_Window (Folder, 2)) = 0, "clear invalidates other windows");
         end;
      else
         declare
            LF : constant Character := ASCII.LF;
            Header : constant String := "Movies 1" & LF & "1" & LF & "1" & LF & "0" & LF;
            Meta : constant String := "1" & LF & "1" & LF & "stale" & LF & "0" & LF;
            Fields : constant String := LF & "ONCE" & LF & "0" & LF & "1" & LF & "0" & LF & "0" & LF & "FALSE" & LF;
         begin
            Reject ("invalid");
            Reject ("unknown" & LF);
            Reject ([1 .. 4097 => 'a']);
            Reject ("Movies 2" & LF & "4097" & LF & "1" & LF & "0" & LF);
            Reject ("Movies 1" & LF & "65" & LF & "1" & LF & "0" & LF);
            Reject (Header & "0" & LF & "trailing");
            Reject (Header & Meta & "7" & Fields & Bars & LF);
            Reject (Header & Meta & "4" & Fields & "https://example.invalid" & LF);
            Reject (Header & Meta & "4" & Fields & Bars & LF);
         end;
         Send (Import_Tab, Path => To_String (Parcel));
         Await (1, 1, 2);
         Send (Stop);
         Await (1, 1, 2, Stopped);
         Send (New_Tab);
         Await (2, 2, 0, Empty);
         Send (Reorder_Tab, 2, Origin => 1);
         Await (2, 1, 0, Empty);
         Send (Reorder_Tab, 1, Origin => 2);
         Await (2, 2, 0, Empty);
         Send (Select_Tab, 1);
         Await (2, 1, 2, Stopped);
         Send (Open_Tab, 2, Bars);
         Await (2, 2, 1);
         Send (New_Tab);
         Await (3, 3, 0, Empty);
         declare
            Copy : constant String := Hostkit.Fs.Join (Folder, "temporary.y4m");
         begin
            Ada.Directories.Copy_File (Bars, Copy);
            Send (Open_Files, Path => Copy);
            Await (3, 3, 1);
            Send (Select_Tab, 2);
            Await (3, 2, 1);
            Ada.Directories.Delete_File (Copy);
            Send (Select_Tab, 3);
            Await (3, 3, 1, Failed);
            Assert (not Bus.Current.Status.Has_Frame, "missing inactive file cannot show stale pixels");
         end;
         Send (Toggle_History);
         for I in 1 .. 500 loop
            exit when not Bus.Current.Status.Remember;
            delay 0.002;
         end loop;
      end if;
      Send (Quit);
   exception
      when others =>  --  AQ: audited exception boundary, stop controller before propagating
         Send (Quit);
         raise;
   end Round;
begin
   Assert (Folder /= "", "tab directory");
   Movies.Settings.Set (Draft, Movies.Settings.Record_History, 1);
   Movies.Settings.Set (Draft, Movies.Settings.Restore_Tabs, 1);
   declare
      Unregistered : Movies.History.Store;
   begin
      Assert (not Movies.History.Save_Window (Unregistered, Folder, 2, Parcel), "registration required");
      Assert (Length (Movies.History.Read_Window (Folder, 2)) = 0, "no session without settings");
   end;
   Round (1);
   Assert (Length (Movies.History.Fetch (Folder, Movies.History.Workspace)) > 0, "saved tab state");
   Round (2);
   Assert (Index (Movies.History.Fetch (Folder, Movies.History.Workspace), "y4m") = 0, "cleared paths");
   Round (3);
   Assert (Length (Movies.History.Fetch (Folder, Movies.History.Workspace)) = 0, "disabled session");
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
end Tabs;
