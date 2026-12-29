with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with GNAT.SHA256;
with Project_Tools.Files;

--  Verify upstream inputs without loading a complete video onto the stack.
function Fixture_Evidence
  (Manifest : String; Root : String := "../videolib/tests/fixtures/"; Generated : String := "";
   Suite_Only : Boolean := False) return Boolean is
   package IO renames Ada.Text_IO;
   package S renames Ada.Streams.Stream_IO;
   package SHA renames GNAT.SHA256;
   File : IO.File_Type;
   Count : Natural := 0;
   Valid : Boolean := True;
   Local : Boolean := False;
   function Matches (Path, Expected : String) return Boolean is
      Input : S.File_Type;
      Data : Ada.Streams.Stream_Element_Array (1 .. 32_768);
      Last : Ada.Streams.Stream_Element_Offset;
      Hash : SHA.Context := SHA.Initial_Context;
   begin
      if not Project_Tools.Files.File_Exists (Path) then
         return False;
      end if;
      S.Open (Input, S.In_File, Path);
      while not S.End_Of_File (Input) loop
         S.Read (Input, Data, Last);
         SHA.Update (Hash, Data (1 .. Last));
      end loop;
      S.Close (Input);
      return SHA.Digest (Hash) = Expected;
   end Matches;
begin
   if not Project_Tools.Files.File_Exists (Manifest) then
      return False;
   end if;
   IO.Open (File, IO.In_File, Manifest);
   while not IO.End_Of_File (File) loop
      declare
         Line : constant String := IO.Get_Line (File);
      begin
         if Ada.Strings.Fixed.Index (Line, "Movies-generated") = 1 then
            exit when Generated = "";
            Local := True;
         elsif Line'Length > 70 and then Line (1 .. 4) = "    " and then Line (69 .. 70) = "  " and then
           (not Suite_Only or else Line (71 .. Line'Last) /= "benchmark/mjpeg_synthetic_1080p.avi") and then
           (Generated = "" or else (Local and then Line (71 .. Line'Last) = Generated))
         then
            Count := Count + 1;
            if not Matches ((if Local then Generated else Root & Line (71 .. Line'Last)), Line (5 .. 68)) then
               Valid := False;
               exit;
            end if;
         end if;
      end;
   end loop;
   IO.Close (File);
   return Valid and Count = (if Generated = "" then (if Suite_Only then 12 else 13) else 1);
end Fixture_Evidence;
