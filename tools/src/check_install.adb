with Ada.Streams.Stream_IO;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Project_Tools.Files;
with Project_Tools.Packaging;
with Project_Tools.Processes; use Project_Tools.Processes;

--  Run only on a fresh disposable CI image. No package is installed on
--  developer machines during builds, tests, coverage or release reporting.
procedure Check_Install is
   package D renames Ada.Directories;
   package F renames Project_Tools.Files;
   package Env renames Ada.Environment_Variables;
   function "+" (Value : String) return Unbounded_String renames Argument;
   Mode : constant String := (if Ada.Command_Line.Argument_Count = 1 then Ada.Command_Line.Argument (1) else "");
   Metadata : constant String := "/usr/share/metainfo/org.movies.localplayer.metainfo.xml";
   Version : constant String := Project_Tools.Packaging.Manifest_Value (F.Read_Raw_File ("alire.toml"), "version");
   Clip : constant String := D.Full_Name ("../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv");
   Original : constant String := GNAT.SHA256.Digest (F.Read_Raw_File (Clip));
   Root : constant String := D.Full_Name ("obj") & "/install-check";
   Prefix : constant String := D.Full_Name ("obj/package") & "/movies";
   Program : constant String :=
     (if Mode = "Linux" then "/usr/bin/movies"
      elsif Mode = "Windows" then Root & "/app/bin/movies.exe"
      else Root & "/Movies.app/Contents/MacOS/movies");
   function Config return String is
      Home : constant String := Env.Value ("HOME", "");
      XDG : constant String := Env.Value ("XDG_CONFIG_HOME", "");
   begin
      if Mode = "Windows" then
         return Env.Value ("APPDATA", "");
      elsif Mode = "Linux" and XDG /= "" then
         return XDG;
      elsif Home = "" then
         return "";
      elsif Mode = "macOS" then
         return Home & "/Library/Application Support";
      else
         return Home & "/.config";
      end if;
   end Config;
   State : constant String := Config & "/movies";
   Sentinel : constant String := State & "/settings.toml";
   Contents : constant String := "# Movies CI preservation check" & ASCII.LF;
   Mounted, Installed : Boolean := False;
   Output : Unbounded_String;

   procedure Cleanup is
   begin
      if Mounted then
         Run ("detach", ".", "/usr/bin/hdiutil", Arguments ([+"detach", +(Root & "/volume")]));
         Mounted := False;
      end if;
      if Installed then
         if Mode = "Linux" then
            Run ("remove", ".", "/usr/bin/sudo", Arguments ([+"-n", +"/usr/bin/dpkg", +"--purge", +"movies"]));
         elsif Mode = "Windows" then
            Run ("uninstall", Root, Root & "/app/unins000.exe",
                 Arguments ([+"/VERYSILENT", +"/SUPPRESSMSGBOXES", +"/NORESTART"]));
         else
            F.Delete_Tree (Root & "/Movies.app");
         end if;
         Installed := False;
      end if;
   end Cleanup;
begin
   if Mode not in "Linux" | "Windows" | "macOS" or else Env.Value ("GITHUB_ACTIONS", "") /= "true"
     or else Env.Value ("MOVIES_DISPOSABLE_INSTALL", "") /= Mode
   then
      raise Program_Error with "requires a disposable Movies installation runner";
   end if;
   if Config = "" or else D.Exists (State) then
      raise Program_Error with "expected an unused Movies configuration directory";
   end if;
   if D.Exists (Root) or else D.Exists (Program) then
      raise Program_Error with "installation target already exists";
   end if;
   D.Create_Directory (Root);
   D.Create_Path (State);
   F.Write_Raw_File (Sentinel, Contents);
   begin
      if Mode = "Linux" then
         if Run_Status ("preflight", ".", "/usr/bin/dpkg-query", Arguments ([+"-W", +"movies"])) /= 1 then
            raise Program_Error with "expected a clean dpkg state";
         end if;
         Run ("install", ".", "/usr/bin/sudo",
              Arguments ([+"-n", +"/usr/bin/dpkg", +"-i", +(Prefix & "_" & Version & "_amd64.deb")]));
      elsif Mode = "Windows" then
         Run ("install", ".", Prefix & "-" & Version & "-setup.exe",
              Arguments ([+"/VERYSILENT", +"/SUPPRESSMSGBOXES", +"/NORESTART", +("/DIR=" & Root & "/app")]));
      else
         Run ("mount", ".", "/usr/bin/hdiutil", Arguments
           ([+"attach", +"-readonly", +"-nobrowse", +"-mountpoint", +(Root & "/volume"),
             +(Prefix & "-" & Version & "-macos.dmg")]));
         Mounted := True;
         Run ("install", Root, "/usr/bin/ditto", Arguments ([+"volume/Movies.app", +"Movies.app"]));
         Cleanup;
      end if;
      Installed := True;
      if Mode = "Linux" then
         F.Require_Contains (Metadata, "<id>org.movies.localplayer</id>", "AppStream identifier");
         F.Require_Contains (Metadata, ">movies.desktop</launchable>", "AppStream launcher");
         F.Require_Contains ("/usr/share/applications/movies.desktop", "Exec=movies -- %F", "launcher");
         F.Require_Contains ("/usr/share/applications/movies.desktop", "Actions=new-window;homepage;", "actions");
         F.Require_Contains ("/usr/share/applications/movies.desktop", "Exec=movies --homepage", "homepage");
         F.Require_Contains ("/usr/share/applications/movies.desktop", "StartupWMClass=movies", "window class");
         F.Require_Contains ("/usr/share/applications/movies.desktop", "Icon=org.movies.localplayer", "icon name");
         F.Require_Contains ("/usr/share/icons/hicolor/scalable/apps/org.movies.localplayer.svg",
                             "<svg", "launcher icon");
      elsif Mode = "Windows" then
         --  The resource directory stores the named GLFW icon as UTF-16LE.
         declare
            use Ada.Streams;
            package IO renames Ada.Streams.Stream_IO;
            File : IO.File_Type;
            Buffer : Stream_Element_Array (1 .. 32_768);
            Last : Stream_Element_Offset;
            Match : Natural := 0;
            Name : constant String := "GLFW_ICON";
         begin
            IO.Open (File, IO.In_File, Program);
            while not IO.End_Of_File (File) loop
               IO.Read (File, Buffer, Last);
               for Byte of Buffer (1 .. Last) loop
                  if Byte = (if Match mod 2 = 1 then 0 else Character'Pos (Name (Match / 2 + 1))) then
                     Match := Match + 1;
                  else
                     Match := Boolean'Pos (Byte = Character'Pos ('G'));
                  end if;
                  exit when Match = 2 * Name'Length;
               end loop;
               exit when Match = 2 * Name'Length;
            end loop;
            IO.Close (File);
            if Match /= 2 * Name'Length then
               raise Program_Error with "missing embedded application icon";
            end if;
         end;
      elsif Mode = "macOS" then
         F.Require_Contains (Root & "/Movies.app/Contents/Info.plist", "movies.icns", "bundle icon");
         F.Require_Contains (Root & "/Movies.app/Contents/Info.plist", "CFBundleDocumentTypes", "Finder types");
         F.Require_Contains (Root & "/Movies.app/Contents/Resources/movies.icns", "icns", "Dock icon");
      end if;
      Run ("version", Root, Program, Arguments ([+"--version"]), Output);
      declare
         Text : constant String := Ada.Strings.Unbounded.To_String (Output);
         Expected : constant String := "Movies " & Version;
      begin
         if Text /= Expected and Text /= Expected & ASCII.LF and Text /= Expected & ASCII.CR & ASCII.LF then
            raise Program_Error with "installed version mismatch";
         end if;
      end;
      Run ("catalogue", Root, Program, Arguments ([+"--help"]), Output);
      if Ada.Strings.Unbounded.Index (Output, "--no-resume") = 0 then
         raise Program_Error with "installed catalogue unavailable";
      end if;
      Run ("open", Root, Program, Arguments ([+"--headless-gui", +Clip]));
      Run ("live", Root, Program, Arguments ([+"--live-smoke", +Clip]));
   exception
      when others =>  --  AQ: audited exception boundary, remove the test install and propagate
         Cleanup;
         raise;
   end;
   Cleanup;
   if Mode = "Linux" and then (D.Exists (Metadata) or else
     D.Exists ("/usr/share/applications/movies.desktop") or else
     D.Exists ("/usr/share/icons/hicolor/scalable/apps/org.movies.localplayer.svg"))
   then
      raise Program_Error with "desktop assets remain after removal";
   end if;
   if not D.Exists (Sentinel) or else F.Read_Raw_File (Sentinel) /= Contents then
      raise Program_Error with "user settings removed or modified";
   end if;
   if D.Exists (Program) or else GNAT.SHA256.Digest (F.Read_Raw_File (Clip)) /= Original then
      raise Program_Error with "uninstall or input preservation failed";
   end if;
   Ada.Text_IO.Put_Line (Mode & " installed, opened and removed Movies " & Version);
end Check_Install;
