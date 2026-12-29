with Ada.Streams.Stream_IO;
with GNAT.SHA256;

separate (Package_Release)
procedure App_Image (Arch : String) is
   use Ada.Streams;
   package IO renames Ada.Streams.Stream_IO;
   Root : constant String := Output & "/Movies.AppDir";
   Binary : constant String := Root & "/" & Program;
   Image : constant String := Destination & "/movies-" & Version & "-linux-x86_64.AppImage";
   Runtime_File : constant String := "obj/ci-pack/runtime-x86_64";
   Notice : constant String := "obj/ci-pack/runtime-LICENSE";
   Squash : constant String := Output & "/movies.squashfs";

   procedure Assemble is
      Source, Result : IO.File_Type;
      Buffer : Stream_Element_Array (1 .. 65_536);
      Last : Stream_Element_Offset;
   begin
      IO.Create (Result, IO.Out_File, Image);
      for Path of P.Dependency_List'[+Runtime_File, +Squash] loop
         IO.Open (Source, IO.In_File, Ada.Strings.Unbounded.To_String (Path));
         while not IO.End_Of_File (Source) loop
            IO.Read (Source, Buffer, Last);
            IO.Write (Result, Buffer (1 .. Last));
         end loop;
         IO.Close (Source);
      end loop;
      IO.Close (Result);
      GNAT.OS_Lib.Set_Executable (Image);
   end Assemble;
begin
   if Arch /= "x86_64" or else GNAT.SHA256.Digest (F.Read_Raw_File (Runtime_File)) /=
     "2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d"
     or else GNAT.SHA256.Digest (F.Read_Raw_File (Notice)) /=
       "aa154fc9070614bbe7921f89db11efd1dba7a1f3a41685958110e2230f9c0ca1"
   then
      raise P.Packaging_Error with "expected the pinned x86_64 AppImage runtime and notice";
   end if;
   D.Create_Directory (Root);
   Run ("copy release tree", ".", Locate_Command ("cp"), Arguments ([+"-a", +(Base & "/."), +Root]));
   D.Create_Directory (Root & "/lib");
   F.Copy_File ("/usr/lib/x86_64-linux-gnu/libglfw.so.3", Root & "/lib/libglfw.so.3");
   F.Copy_File ("/usr/share/doc/libglfw3/copyright", Root & "/share/doc/movies/GLFW-COPYRIGHT");
   F.Copy_File (Notice, Root & "/share/doc/movies/AppImage-LICENSE");
   Run ("use bundled GLFW", ".", Locate_Command ("patchelf"),
        Arguments ([+"--set-rpath", +"$ORIGIN/../lib", +Binary]));
   Run ("AppRun", Root, Locate_Command ("ln"), Arguments ([+"-s", +Program, +"AppRun"]));
   F.Copy_File (Icon, Root & "/org.movies.localplayer.svg");
   declare
      Launcher : constant String := F.Read_Raw_File (Desktop);
      Key : constant String := "TryExec=movies" & ASCII.LF;
      At_Key : constant Positive := Ada.Strings.Fixed.Index (Launcher, Key);
   begin
      --  Desktop integration must work even when movies is absent from PATH.
      F.Write_Text_File
        (Root & "/movies.desktop", Ada.Strings.Fixed.Delete (Launcher, At_Key, At_Key + Key'Length - 1));
   end;
   Run ("compress AppDir", ".", Locate_Command ("mksquashfs"),
        Arguments ([+Root, +Squash, +"-noappend", +"-all-root", +"-comp", +"zstd", +"-no-progress"]));
   Assemble;
   Run ("AppImage smoke", Output, D.Full_Name (Image),
        Arguments ([+"--appimage-extract-and-run", +"--headless-smoke"]));
   Run ("AppImage resources", Output, D.Full_Name (Image),
        Arguments ([+"--appimage-extract-and-run", +"--headless-gui",
                    +D.Full_Name ("../videolib/tests/fixtures/generated/y4m_bars_420_32x24.y4m")]));
   F.Delete_Tree (Root);
   D.Delete_File (Squash);
end App_Image;
