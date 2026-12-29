with Ada.Strings.Unbounded;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Text_IO;
with Hostkit.Fs;
with Hostkit.Metadata;
with Imagelib;
with Movies.Commands;
with Movies.Media;
with Videolib;

--  Delay the third rename with strace so the competing writer wins publication.
procedure Replace_Probe is
   package FS renames Hostkit.Fs;
   package Meta renames Hostkit.Metadata;
   use type Videolib.Status_Code, FS.Delete_Tree_Outcome, Meta.Entry_Identity;
   Folder : constant String := FS.Create_Temporary_Directory ("movies-replace-probe");
   Rollback : constant Boolean := Ada.Command_Line.Argument_Count = 1
     and then Ada.Command_Line.Argument (1) = "--rollback";
   Image : Imagelib.Image;
   S : Movies.Commands.Snapshot;
   Track : Videolib.Track_Id;
begin
   if Folder = "" then
      raise Program_Error with "missing temporary directory";
   end if;
   Movies.Media.Prepare
     ("../videolib/tests/fixtures/generated/y4m_bars_420_32x24.y4m", S, Track, Image);
   declare
      Path : constant String := FS.Join (Folder, "export.png");
      Rival : constant String := FS.Join (Folder, "rival");
      Backup : constant String := FS.Join (Path & ".movies-save-1", "original.png");
      File : Ada.Text_IO.File_Type;
   begin
      if S.Error /= Videolib.Ok or else Movies.Media.Save (Path, Image) /= Videolib.Ok then
         raise Program_Error with "cannot stage fixture";
      end if;
      Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Rival);
      Ada.Text_IO.Put_Line (File, "other writer");
      Ada.Text_IO.Close (File);
      declare
         Original : constant Meta.Entry_Identity := Meta.Entry_Identity_Of (Path);
         Expected : constant Ada.Strings.Unbounded.Unbounded_String := Movies.Media.PNG_Revision (Path);
         Status : Videolib.Status_Code;
      begin
         declare
            task Writer;
            task body Writer is
            begin
               for I in 1 .. 3_000 loop
                  exit when Rollback;
                  exit when Ada.Directories.Exists (Backup) and then FS.Create_Hard_Link (Rival, Path);
                  delay 0.001;
               end loop;
            end Writer;
         begin
            Status := Movies.Media.Save (Path, Image, Expected);
         end;
         if Rollback then
            if Status /= Videolib.Io_Error or else not Original.Available
              or else Meta.Entry_Identity_Of (Path) /= Original or else Ada.Directories.Exists (Path & ".movies-save-1")
            then
               raise Program_Error with "expected rollback in " & Folder;
            end if;
         elsif Status /= Videolib.Io_Error or else not Original.Available
           or else Meta.Entry_Identity_Of (Backup) /= Original
           or else Meta.Entry_Identity_Of (Path) /= Meta.Entry_Identity_Of (Rival)
           or else Ada.Directories.Exists (Path & ".movies-save-1/new.png")
         then
            raise Program_Error with "expected intact rival and recoverable original in " & Folder;
         end if;
      end;
   end;
   if FS.Delete_Tree_No_Follow (Folder) /= FS.Tree_Deleted then
      raise Program_Error with "cleanup failed";
   end if;
   Ada.Text_IO.Put_Line ("PASS");
end Replace_Probe;
