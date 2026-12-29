with Ada.Streams.Stream_IO;
with GNAT.SHA256;

separate (Package_Release)
procedure Checksums (Host_OS : String) is
   use Ada.Streams;
   use Ada.Strings.Unbounded;
   package IO renames Ada.Streams.Stream_IO;
   Stem : constant String := "movies-" & Version;
   Platform : constant String := Host_OS & "-" & Machine;
   Expected : Paths.Set;
   Lines : P.Unbounded_String;
begin
   if Host_OS = "linux" then
      for Ext of P.Dependency_List'[+".AppImage", +".deb", +".rpm", +".tar.gz"] loop
         Expected.Include (Stem & "-" & Platform & To_String (Ext));
      end loop;
   elsif Host_OS = "macos" then
      Expected.Include (Stem & "-" & Platform & ".dmg");
      Expected.Include (Stem & "-" & Platform & ".tar.gz");
   elsif Host_OS = "windows" then
      Expected.Include (Stem & "-" & Platform & ".zip");
      Expected.Include (Stem & "-setup.exe");
   else
      raise P.Packaging_Error with "unknown package format";
   end if;
   for Name of Expected loop
      declare
         Input : IO.File_Type;
         Hash : GNAT.SHA256.Context := GNAT.SHA256.Initial_Context;
         Buffer : Stream_Element_Array (1 .. 65_536);
         Last : Stream_Element_Offset;
      begin
         IO.Open (Input, IO.In_File, Destination & "/" & Name);
         if IO.End_Of_File (Input) then
            raise P.Packaging_Error with "empty package " & Name;
         end if;
         while not IO.End_Of_File (Input) loop
            IO.Read (Input, Buffer, Last);
            GNAT.SHA256.Update (Hash, Buffer (1 .. Last));
         end loop;
         IO.Close (Input);
         Append (Lines, GNAT.SHA256.Digest (Hash) & "  " & Name & ASCII.LF);
      end;
   end loop;
   F.Write_Raw_File (Destination & "/SHA256SUMS-" & Platform, To_String (Lines));
end Checksums;
