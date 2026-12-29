with Ada.Real_Time;
separate (Movies_Tests)
procedure Track_Controls (T : in out Context) is
   pragma Unreferenced (T);
   use type Hostkit.Fs.Delete_Tree_Outcome;
   package Pref renames Movies.Settings;
   Folder : aliased constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-tracks");
   Clip : constant String := Root & "generated/mkv_raw_laced_8x6.mkv";
   Draft : Pref.Values;
   OK : Boolean;
begin
   Pref.Set (Draft, Pref.Auto_Captions, 1);
   Pref.Set (Draft, Pref.Text_Language, 2);
   Pref.Set (Draft, Pref.Audio_Language, 1);
   declare
      Bus : aliased Channel;
      Worker : Controller (Bus'Access, Folder'Access, False);
      procedure Send (Kind : Action; Target : Videolib.Tick := 0) is
      begin
         Bus.Send ((Kind, Target, To_Unbounded_String (Clip), False, Bus.Current.Status.Id, Draft, 0), OK);
         Assert (OK, Kind'Image);
      end Send;
      procedure Wait_For (Kind : Action) is
      begin
         for I in 1 .. 500 loop
            declare
               S : constant Snapshot := Bus.Current.Status;
            begin
               Assert (S.Error = Videolib.Ok, Kind'Image & " " & S.Error'Image);
               if (case Kind is
                      when Open_Files => S.State = Playing and S.Captions and S.Has_Frame,
                      when Pause => S.State = Paused,
                      when Apply_Settings => Pref.Get (S.Prefs, Pref.Audio_Delay) = 120,
                      when Set_Volume => S.Volume = 42,
                      when Toggle_Mute => S.Muted,
                      when Subtitles => not S.Captions,
                      when Next_Subtitle => S.Captions and S.Text_Tracks.Current = 1,
                      when others => False)
               then
                  return;
               end if;
            end;
            delay 0.002;
         end loop;
         Assert (False, "timeout " & Kind'Image);
      end Wait_For;
   begin
      declare
         Initial : View;
      begin
         Bus.Initialized (Initial);
         Assert (Pref.Geometry (Initial.Status.Prefs).Width = 960, "default window");
      end;
      Send (Apply_Settings);
      Send (Open_Files);
      Wait_For (Open_Files);
      Send (Pause);
      Wait_For (Pause);
      Pref.Set (Draft, Pref.Balance, -35);
      Pref.Set (Draft, Pref.Audio_Delay, 120);
      Pref.Set (Draft, Pref.Preserve_Pitch, 0);
      Send (Apply_Settings);
      Wait_For (Apply_Settings);
      Assert (Bus.Current.Status.State = Paused and Pref.Get (Bus.Current.Status.Prefs, Pref.Balance) = -35,
              "sound adjustment preserves pause");
      Send (Set_Volume, 42);
      Wait_For (Set_Volume);
      Send (Toggle_Mute);
      Wait_For (Toggle_Mute);
      Send (Subtitles);
      Wait_For (Subtitles);
      declare
         Name : constant String := Folder & "/swap.srt";
         File : Ada.Text_IO.File_Type;
      begin
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
         Ada.Text_IO.Put_Line (File, "1");
         Ada.Text_IO.Put_Line (File, "00:00:00,000 --> 00:00:10,000");
         Ada.Text_IO.Put_Line (File, "External");
         Ada.Text_IO.Close (File);
         Bus.Send ((Kind => Open_Subtitle, Source => Bus.Current.Status.Id,
                    Path => To_Unbounded_String (Name), others => <>), OK);
         Assert (OK, "select external");
         declare
            use Ada.Real_Time;
            Deadline : constant Ada.Real_Time.Time := Clock + Seconds (5);
         begin
            loop
               declare
                  S : constant Snapshot := Bus.Current.Status;
               begin
                  Assert (S.Error = Videolib.Ok, "external subtitle " & S.Error'Image);
                  exit when S.Text_Tracks.Current = 0 and To_String (S.Cue) = "External";
                  Assert (Clock < Deadline, "external selection " & S.State'Image & S.Position.Value'Image);
               end;
               delay 0.002;
            end loop;
         end;
         Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
         Ada.Text_IO.Put_Line (File, "1");
         Ada.Text_IO.Put_Line (File, "00:00:00,000 --> 00:00:10,000");
         Ada.Text_IO.Put_Line (File, String'(1 .. 4_095 => 'a') & "€end");
         Ada.Text_IO.Close (File);
         Bus.Send ((Kind => Open_Subtitle, Source => Bus.Current.Status.Id,
                    Path => To_Unbounded_String (Name), others => <>), OK);
         Assert (OK, "select long cue");
         for I in 1 .. 2_500 loop
            exit when Bus.Current.Status.Cue_Clipped;
            delay 0.002;
         end loop;
         Assert (Bus.Current.Status.Cue_Clipped and Length (Bus.Current.Status.Cue) = 4_095,
                 "truncation preserves UTF-8");
      end;
      Send (Next_Subtitle, 1);
      Wait_For (Next_Subtitle);
      Assert (not Bus.Current.Status.Cue_Clipped and Length (Bus.Current.Status.Cue) < 4_095,
              "clear while loading embedded text");
      Send (Subtitles);
      Wait_For (Subtitles);
      Send (Subtitles);
      Wait_For (Next_Subtitle);
      Pref.Resize (Draft, (1234, 678));
      Send (Quit, Save_Window_Size);
   exception
      when others =>  --  AQ: audited exception boundary, stop the worker before propagating
         Bus.Send ((Kind => Quit, others => <>), OK);
         raise;
   end;
   declare
      Store : Movies.History.Store;
   begin
      Movies.History.Initialize (Store, Folder);
      Assert (Pref.Geometry (Movies.History.Options (Store).Display).Width = 1234 and
              Pref.Geometry (Movies.History.Options (Store).Display).Height = 678, "restore window");
      Assert (Movies.History.Options (Store).Volume = 42 and Movies.History.Options (Store).Muted,
              "gain and mute survived restart");
      Assert (Pref.Get (Movies.History.Options (Store).Display, Pref.Auto_Captions) = 1,
              "automatic captions survived restart");
   end;
   for Pass in 1 .. 2 loop
      declare
         Bus : aliased Channel;
         Worker : Controller (Bus'Access, Folder'Access, True);
         Initial : View;
         procedure Post (Kind : Action; Target : Videolib.Tick := 0) is
         begin
            Bus.Send ((Kind, Target, To_Unbounded_String (Bars), False, Bus.Current.Status.Id, Draft, 0), OK);
            Assert (OK, Kind'Image);
         end Post;
         procedure Await_Frame (State : Phase; After_Seek : Boolean := False) is
         begin
            for I in 1 .. 500 loop
               declare
                  S : constant Snapshot := Bus.Current.Status;
               begin
                  Assert (S.Error = Videolib.Ok, "restart status " & S.Error'Image);
                  if S.State = State and S.Has_Frame and S.Position.Known and
                    (not After_Seek or (S.Requested.Known and S.Requested.Value = 40_000_000))
                  then
                     Assert (S.Video.Current = 1 and S.Muted and S.Volume = 42, "restart selection and gain");
                     if After_Seek then
                        Assert (S.Position.Value >= 40_000_000, "no earlier frame on resume");
                     end if;
                     return;
                  end if;
               end;
               delay 0.002;
            end loop;
            Assert (False, "restart timed out" & Pass'Image);
         end Await_Frame;
      begin
         Bus.Initialized (Initial);
         if Pass = 1 then
            Post (Toggle_History);
         end if;
         Post (Open_Files);
         Await_Frame (Playing, Pass = 2);
         if Pass = 1 then
            Post (Pause);
            Await_Frame (Paused);
            Post (Seek_To, 40_000_000);
            Await_Frame (Paused, True);
            Assert (Bus.Current.Status.Position.Value = 40_000_000, "actual position before quit");
         end if;
         Post (Quit);
      exception
         when others =>  --  AQ: audited exception boundary, stop the worker before propagating
            Bus.Send ((Kind => Quit, others => <>), OK);
            raise;
      end;
   end loop;
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
end Track_Controls;
