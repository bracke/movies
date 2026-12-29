with Ada.Directories;
with Ada.Text_IO;
with Hostkit.Fs;
with Imagelib;
with Movies.Commands;
with Movies.Media;
with Videolib;

--  Run under file write fault injection in a disposable directory.
procedure Export_Probe is
   use type Videolib.Status_Code, Hostkit.Fs.Delete_Tree_Outcome;
   Folder : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-export-probe");
   Image : Imagelib.Image;
   S : Movies.Commands.Snapshot;
   Track : Videolib.Track_Id;
begin
   if Folder = "" then
      raise Program_Error with "missing temporary directory";
   end if;
   Movies.Media.Prepare
     ("../videolib/tests/fixtures/generated/y4m_bars_420_32x24.y4m", S, Track, Image);
   if S.Error /= Videolib.Ok then
      raise Program_Error with S.Error'Image;
   end if;
   declare
      Path : constant String := Hostkit.Fs.Join (Folder, "export.png");
      Status : constant Videolib.Status_Code := Movies.Media.Save (Path, Image);
      Passed : constant Boolean := Status = Videolib.Io_Error and then not Ada.Directories.Exists (Path)
        and then not Ada.Directories.Exists (Path & ".movies-save-1");
   begin
      if Hostkit.Fs.Delete_Tree_No_Follow (Folder) /= Hostkit.Fs.Tree_Deleted or else not Passed then
         raise Program_Error with "expected failed export and cleanup, got " & Status'Image;
      end if;
   end;
   Ada.Text_IO.Put_Line ("PASS");
end Export_Probe;
