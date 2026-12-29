with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Characters.Handling;
with Ada.Strings.Fixed;
with Project_Tools.Text;
with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Directories;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Movies_Tools_Config;
with Project_Tools.Files;
with Project_Tools.Packaging;
with Project_Tools.Processes;

--  Stage a self-contained application tree. Native installers are explicit choices.
procedure Package_Release is
   package P renames Project_Tools.Packaging;
   package F renames Project_Tools.Files;
   package D renames Ada.Directories;
   use Project_Tools.Processes;
   function "+" (S : String) return P.Unbounded_String renames Ada.Strings.Unbounded.To_Unbounded_String;
   Manifest : constant String := F.Read_Raw_File ("alire.toml");
   Source_Version : constant String := P.Manifest_Value (Manifest, "version");
   Target : constant String :=
     (if Ada.Command_Line.Argument_Count = 0 then "--stage" else Ada.Command_Line.Argument (1));
   Downloads : constant Boolean := Target = "--downloads";
   function Distribution_Version return String is
      Build : constant String := Ada.Environment_Variables.Value ("MOVIES_BUILD_ID", "");
   begin
      if not Downloads or else Build = "" then
         return Source_Version;
      end if;
      if Build'Length /= 26 or else Build (13 .. 14) /= ".g"
        or else (for some C of Build (1 .. 12) => C not in '0' .. '9')
        or else (for some C of Build (15 .. 26) => C not in '0' .. '9' | 'a' .. 'f')
      then
         raise P.Packaging_Error with "invalid MOVIES_BUILD_ID";
      end if;
      return Source_Version & "-" & Build;
   end Distribution_Version;
   Version : constant String := Distribution_Version;
   function Package_For (Host : String) return String is
     (if Downloads then "--" & Host else Target);
   Format : constant String := Package_For (Movies_Tools_Config.Alire_Host_OS);
   function Architecture (Value : String) return String is
     (if Value = "aarch64" then "arm64" else Value);
   Machine : constant String := Architecture (Movies_Tools_Config.Alire_Host_Arch);
   Mac_Platform : constant String := (if Downloads then "macos-" & Machine else "macos");
   Windows : constant Boolean := Movies_Tools_Config.Alire_Host_OS = "windows";
   Program : constant String := (if Windows then "bin/movies.exe" else "bin/movies");
   Output : constant String := "obj/package";
   Destination : constant String := (if Downloads then Output & "/downloads" else Output);
   Base : constant String := Output & "/movies-" & Version;
   Desktop : constant String := "share/applications/movies.desktop";
   Metadata : constant String := "share/metainfo/org.movies.localplayer.metainfo.xml";
   Icon : constant String := "share/icons/hicolor/scalable/apps/org.movies.localplayer.svg";
   App : constant P.Application :=
     (Program => +"movies", Display_Name => +"Movies", Identifier => +"org.movies.localplayer",
      Summary => +P.Manifest_Value (Manifest, "description"), Description => +"Play local movies with sound.",
      Maintainer => +"Bent Bracke", Homepage => +"https://github.com/bracke/movies",
      License => +P.Manifest_Value (Manifest, "licenses"),
      Deb_Section => +"video", Mac_Category => +"public.app-category.video", Mac_Icon => +"packaging/movies.icns");
   package Paths is new Ada.Containers.Indefinite_Ordered_Sets (String);
   Payload : Paths.Set;

   procedure Include_File (Source, Target : String) is
   begin
      F.Copy_File (Source, Target);
      Payload.Include (D.Full_Name (Target));
   end Include_File;

   procedure Check_Tree (Folder : String) is
   begin
      for Item of F.List_Tree (Folder, "*") loop
         declare
            Name : constant String := Ada.Strings.Unbounded.To_String (Item);
         begin
            if not Payload.Contains (D.Full_Name (Name)) then
               raise P.Packaging_Error with "unexpected staged file " & Name;
            end if;
         end;
      end loop;
   end Check_Tree;

   procedure Stage (Path : String) is
      Dest : constant String := Base & "/" & Path;
   begin
      D.Create_Path (D.Containing_Directory (Dest));
      Include_File (Path, Dest);
   end Stage;

   procedure Runtime (Host : String) is
      use Ada.Strings.Unbounded;
      use Ada.Strings.Fixed;
      Raw : P.Unbounded_String;
      Found : Boolean := False;

      procedure Bundle (Line : String; Number : Positive) is
         pragma Unreferenced (Number);
         Arrow : constant Natural := Index (Line, "=> ");
         Address : constant Natural := Index (Line, " (0x", Ada.Strings.Backward);
      begin
         if Arrow = 0 then
            return;
         elsif Address <= Arrow + 3 then
            raise P.Packaging_Error with "unresolved DLL " & Line;
         end if;
         declare
            Name : constant String := Trim (Line (Arrow + 3 .. Address - 1), Ada.Strings.Both);
            Path : constant String :=
              (if Name'Length >= 3 and then Name (1) = '/' and then Name (3) = '/'
               then Ada.Characters.Handling.To_Upper (Name (2)) & ":" & Name (3 .. Name'Last)
               else Name);
            Lower : constant String := Ada.Characters.Handling.To_Lower (Path);
            File : constant String := D.Simple_Name (Path);
         begin
            Found := True;
            if Index (Lower, "/windows/") = 3 or else Index (Lower, "\windows\") = 3
              or else Ada.Characters.Handling.To_Lower (File) = "vulkan-1.dll"
            then
               return;
            end if;
            if not F.File_Exists (Path) or else not Project_Tools.Text.Ends_With (Lower, ".dll") then
               raise P.Packaging_Error with "invalid DLL " & Path;
            end if;
            Include_File (Path, Base & "/bin/" & File);
            Ada.Text_IO.Put_Line ("bundled " & File);
         end;
      end Bundle;
   begin
      if Windows then
         Run ("DLL dependencies", ".", Locate_Command ("ldd"), Arguments ([Argument (Program)]), Raw);
         Project_Tools.Text.For_Each_Line (To_String (Raw), Bundle'Access);
         if not Found then
            raise P.Packaging_Error with "no DLL inventory";
         end if;
      elsif Host = "linux" then
         Run ("strip debug information", ".", Locate_Command ("strip"),
              Arguments ([Argument ("--strip-debug"), Argument (Base & "/" & Program)]));
         Run ("ELF dependencies", ".", Locate_Command ("readelf"),
              Arguments ([Argument ("-d"), Argument (Base & "/" & Program)]), Raw);
         if Count (Raw, "(RPATH)") + Count (Raw, "(RUNPATH)") /= Count (Raw, "[/usr/lib]") then
            raise P.Packaging_Error with "unexpected runtime search path, rebuild with gprbuild -R";
         end if;
      end if;
   end Runtime;

   procedure Archive (Host_OS : String) is separate;
   procedure Checksums (Host_OS : String) is separate;
   procedure App_Image (Arch : String) is separate;

   procedure Debian (Host, Arch : String) is
      use Ada.Strings.Unbounded;
      Work : constant String := Output & "/debian-" & Version;
      Tree : constant String := Work & "/tree";
      Root : constant String := Tree & "/usr/lib/movies";
      Control : constant String := Tree & "/DEBIAN/control";
      Raw, Depends : P.Unbounded_String;
      Package_Path : constant String := D.Full_Name (Output) & "/movies_" & Version & "_amd64.deb";
   begin
      if Host /= "linux" or Arch /= "x86_64" then
         raise P.Packaging_Error with "Debian staging requires Linux x86_64";
      end if;
      D.Create_Path (Tree & "/DEBIAN");
      D.Create_Path (Work & "/debian");
      D.Create_Path (Tree & "/usr/bin");
      D.Create_Path (Tree & "/usr/share/applications");
      D.Create_Path (Tree & "/usr/share/doc/movies");
      D.Create_Path (Tree & "/usr/share/metainfo");
      Include_File (Metadata, Tree & "/usr/" & Metadata);
      Include_File (Desktop, Tree & "/usr/" & Desktop);
      D.Create_Path (D.Containing_Directory (Tree & "/usr/" & Icon));
      Include_File (Icon, Tree & "/usr/" & Icon);
      Include_File ("LICENSE", Tree & "/usr/share/doc/movies/copyright");
      for File of F.List_Tree (Base, "*") loop
         declare
            Name : constant String := To_String (File);
            Dest : constant String := Root & Name (Base'Length + 1 .. Name'Last);
         begin
            D.Create_Path (D.Containing_Directory (Dest));
            Include_File (Name, Dest);
         end;
      end loop;
      Run ("program permissions", Tree, Locate_Command ("chmod"),
           Arguments ([Argument ("0755"), Argument ("usr/lib/movies/bin/movies")]));
      if not D.Exists (Tree & "/usr/bin/movies") then
         Run ("launcher", Tree & "/usr/bin", Locate_Command ("ln"),
              Arguments ([Argument ("-s"), Argument ("../lib/movies/bin/movies"), Argument ("movies")]));
      end if;
      F.Write_Text_File (Work & "/debian/control", "Source: movies" & ASCII.LF);
      Run ("dependencies", Work, Locate_Command ("dpkg-shlibdeps"),
           Arguments ([Argument ("-O"), Argument ("tree/usr/lib/movies/bin/movies")]), Raw);
      for Value of P.Shared_Library_Dependencies (To_String (Raw)) loop
         Append (Depends, To_String (Value) & ", ");
      end loop;
      if Length (Depends) = 0 then
         raise P.Packaging_Error with "missing ELF dependencies";
      end if;
      F.Write_Text_File
        (Control, "Package: movies" & ASCII.LF & "Version: " & Version & ASCII.LF &
         "Section: video" & ASCII.LF & "Architecture: amd64" & ASCII.LF & "Maintainer: Bent Bracke" & ASCII.LF &
         "Depends: " & To_String (Depends) & "libpulse0, fonts-dejavu-core" & ASCII.LF &
         "Description: Local audiovisual player using Videolib and Guikit" & ASCII.LF);
      Payload.Include (D.Full_Name (Control));
      Payload.Include (D.Full_Name (Tree & "/usr/bin/movies"));
      Check_Tree (Tree);
      Run ("package permissions", Work, Locate_Command ("chmod"),
           Arguments ([Argument ("-R"), Argument ("go-w,a+rX"), Argument ("tree")]));
      Run ("deb", Work, Locate_Command ("dpkg-deb"),
           Arguments ([Argument ("--root-owner-group"), Argument ("-Zgzip"), Argument ("-z3"),
                       Argument ("--build"),
                       Argument ("tree"), Argument (Package_Path)]));
   end Debian;
begin
   if Target not in "--downloads" | "--stage" | "--deb" | "--linux" | "--macos" | "--windows"
     or Ada.Command_Line.Argument_Count > 1 then
      raise Constraint_Error with "package_release [--downloads|--stage|--deb|--linux|--macos|--windows]";
   end if;
   F.Require_Contains ("src/movies.ads", """" & Source_Version & """", "version mismatch");
   Stage (Program);
   if not Windows then
      GNAT.OS_Lib.Set_Executable (Base & "/" & Program);
   end if;
   Runtime (Movies_Tools_Config.Alire_Host_OS);
   Stage ("share/catalogs/movies.catalog");
   D.Create_Path (Base & "/share/doc/movies");
   Include_File ("LICENSE", Base & "/share/doc/movies/LICENSE");
   Stage (Icon);
   if Format in "--linux" | "--deb" then
      Stage (Desktop);
      Stage (Metadata);
   end if;
   Stage ("LICENSE");
   Stage ("README.md");
   for File of F.List_Tree ("docs", "*.md") loop
      Stage (Ada.Strings.Unbounded.To_String (File));
   end loop;
   Stage ("docs/bindings.txt");
   Check_Tree (Base);
   Run ("staged CLI", Base, D.Full_Name (Base & "/" & Program), Arguments ([Argument ("--version")]));
   if Downloads then
      --  Never mix packages from two runs or upload stale outputs.
      D.Create_Directory (Destination);
      Run ("release smoke", Base, D.Full_Name (Base & "/" & Program), Arguments ([+"--headless-smoke"]));
   end if;
   if Target = "--deb" then
      Debian (Movies_Tools_Config.Alire_Host_OS, Movies_Tools_Config.Alire_Host_Arch);
   elsif Format = "--linux" then
      P.Build_Linux_Packages (App, Base, Version, Destination,
        Extras => [(+Desktop, +("/usr/" & Desktop)), (+Icon, +("/usr/" & Icon)),
                   (+Metadata, +("/usr/" & Metadata))],
        Deb_Recommends => [+"libpulse0", +"fonts-dejavu-core"], Rpm_Recommends => [+"pulseaudio-libs"]);
      if Downloads then
         App_Image (Machine);
      end if;
   elsif Format = "--macos" then
      P.Build_Mac_Disk_Image (App, Base, Version, Destination, Mac_Platform,
        Documents => [(+"Matroska", +"org.matroska.mkv", +"public.movie", +"mkv", +"video/x-matroska"),
                      (+"WebM", +"org.webmproject.webm", +"public.movie", +"webm", +"video/webm"),
                      (+"MP4", +"public.mpeg-4", +"public.movie", +"mp4", +"video/mp4"),
                      (+"QuickTime", +"com.apple.quicktime-movie", +"public.movie", +"mov", +"video/quicktime"),
                      (+"AVI", +"public.avi", +"public.movie", +"avi", +"video/x-msvideo"),
                      (+"GIF", +"com.compuserve.gif", +"public.image", +"gif", +"image/gif")]);
   elsif Format = "--windows" then
      P.Build_Windows_Installer ("packaging/movies.iss", D.Full_Name (Base), Version,
                                 D.Full_Name (Destination), "movies-" & Version & "-setup");
   elsif Downloads then
      raise P.Packaging_Error with "unsupported distribution platform";
   end if;
   if Downloads then
      Archive (Movies_Tools_Config.Alire_Host_OS);
      Checksums (Movies_Tools_Config.Alire_Host_OS);
   end if;
   Ada.Text_IO.Put_Line (Base);
end Package_Release;
