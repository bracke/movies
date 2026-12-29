with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Hostkit.Host;
with Hostkit.Resources;

separate (Movies_Tests)
procedure Desktop (T : in out Context) is
   pragma Unreferenced (T);
   package Env renames Ada.Environment_Variables;
   package Bar renames Movies.Taskbar;
   use type Hostkit.Host.Kind, Hostkit.Fs.Delete_Tree_Outcome;
begin
   if Hostkit.Host.Current /= Hostkit.Host.Linux then
      Ada.Text_IO.Put_Line ("SKIP Linux launcher actions");
      return;
   end if;
   declare
      Root : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-desktop");
      Target : constant String := Root & "/user/applications/movies.desktop";
      Old_Home : constant String := Env.Value ("XDG_DATA_HOME", "");
      Old_Dirs : constant String := Env.Value ("XDG_DATA_DIRS", "");
      Old_Desktop : constant String := Env.Value ("XDG_CURRENT_DESKTOP", "");
      Old_Bus : constant String := Env.Value ("DBUS_SESSION_BUS_ADDRESS", "");
      State : Bar.Menu;
      Bus : Channel;
      Rows : Queues.Vector;
      procedure Restore (Name, Value : String) is
      begin
         if Value = "" then
            Env.Clear (Name);
         else
            Env.Set (Name, Value);
         end if;
      end Restore;
      procedure Finish is
      begin
         Restore ("XDG_DATA_HOME", Old_Home);
         Restore ("XDG_DATA_DIRS", Old_Dirs);
         Restore ("XDG_CURRENT_DESKTOP", Old_Desktop);
         Restore ("DBUS_SESSION_BUS_ADDRESS", Old_Bus);
         Assert (Hostkit.Fs.Delete_Tree_No_Follow (Root) = Hostkit.Fs.Tree_Deleted, "launcher cleanup");
      end Finish;
      function Has (Fragment : String; Section : String := "") return Boolean is
         use Ada.Text_IO;
         File : File_Type;
         Found : Boolean := False;
         Active : Boolean := Section = "";
      begin
         Open (File, In_File, Target);
         while not End_Of_File (File) loop
            declare
               Line : constant String := Get_Line (File);
            begin
               if Section /= "" and then Line'Length > 0 and then Line (1) = '[' then
                  Active := Line = Section;
               end if;
               Found := Active and then Ada.Strings.Fixed.Index (Line, Fragment) /= 0;
            end;
            exit when Found;
         end loop;
         Close (File);
         return Found;
      end Has;
   begin
      Assert (Root /= "", "temporary desktop");
      Ada.Directories.Create_Path (Root & "/system/applications");
      Ada.Directories.Copy_File (Hostkit.Resources.Beside_Executable ("share/applications/movies.desktop"),
                                 Root & "/system/applications/movies.desktop");
      Env.Set ("XDG_DATA_HOME", Root & "/user");
      Env.Set ("XDG_DATA_DIRS", Root & "/system");
      Env.Set ("XDG_CURRENT_DESKTOP", "GNOME");
      Env.Set ("DBUS_SESSION_BUS_ADDRESS", "unix:path=" & Root & "/missing-bus");
      Assert (To_String (Hostkit.Fs.Application_Data_Directories (1)) = Root & "/user",
              "isolated application data");
      Bar.Connect (State);
      Bar.Refresh (State, Bus);
      Assert (not Ada.Directories.Exists (Target), "no publication without a history owner");
      Env.Set ("XDG_CURRENT_DESKTOP", "Plasma:KDE");
      Bar.Connect (State);
      Rows.Append (Queue_Item'(1, To_Unbounded_String (Root & "/Films 100%/A clip.mkv")));
      Bus.Offer (Rows, False, True);
      Bar.Refresh (State, Bus);
      Assert (Has ("Actions=new-window;homepage;recent-1;recent-2;") and
              Has ("Films 100%%/A clip.mkv"), "escaped path");
      Assert (Has ("StartupWMClass=movies") and Bar.Chosen = "", "launcher identity");
      Assert (Has ("Icon=org.movies.localplayer", "[Desktop Action new-window]"), "new window icon");
      Assert (Has ("Exec=movies --homepage", "[Desktop Action homepage]"), "homepage with recent items");
      Bus.Offer (Queues.Empty_Vector, True, False);
      Bar.Refresh (State, Bus);
      Assert (Has ("Actions=new-window;homepage;") and Has ("[Desktop Action new-window]"), "permanent new window");
      Assert (Has ("Icon=org.movies.localplayer", "[Desktop Action new-window]"), "icon after clearing history");
      Assert (Has ("Name=Movies homepage", "[Desktop Action homepage]") and
              Has ("Exec=movies --homepage", "[Desktop Action homepage]"), "permanent homepage");
      Bar.Refresh (State, Bus, Drain => True);
      Assert (Bar.Failed (State), "unreachable KDE history service reported");
      Assert (not Has ("recent-") and not Has ("A clip"), "removed launcher history");
      Finish;
   exception
      when others =>
         Finish;
         raise;
   end;
end Desktop;
