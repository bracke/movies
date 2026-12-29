with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with GNAT.SHA256;
with Project_Tools.Files;

package body Evidence_Inputs is
   package F renames Project_Tools.Files;
   package D renames Ada.Directories;
   package H renames GNAT.SHA256;
   package Paths is new Ada.Containers.Indefinite_Ordered_Sets (String);

   function Fingerprint return String is
      Files : Paths.Set;
      Context : H.Context := H.Initial_Context;
      procedure Tree (Root : String) is
      begin
         for Name of F.List_Tree (Root) loop
            declare
               Path : constant String := Ada.Strings.Unbounded.To_String (Name);
            begin
               if D.Extension (Path) /= "o" then
                  Files.Include (Path);
               end if;
            end;
         end loop;
      end Tree;
      procedure Project (Root : String) is
         Search : D.Search_Type;
         Item : D.Directory_Entry_Type;
      begin
         Files.Include (Root & "/alire.toml");
         Tree (Root & "/src");
         D.Start_Search (Search, Root, "*.gpr", [D.Ordinary_File => True, others => False]);
         while D.More_Entries (Search) loop
            D.Get_Next_Entry (Search, Item);
            Files.Include (Root & "/" & D.Simple_Name (Item));
         end loop;
         D.End_Search (Search);
      end Project;
      Lock : Ada.Text_IO.File_Type;
      Key : constant String := "path = """;
      Prefix : constant String := Key & "../";
   begin
      Project (".");
      Project ("tests");
      Project ("tools");
      Tree ("tools/bench");
      Tree ("packaging");
      Tree ("share");
      Tree (".github/workflows");
      Tree (".github/actions");
      Tree ("ci");
      Files.Include ("tests/fixtures/MANIFEST.md");
      Files.Include ("docs/api.gpr");
      Files.Include ("docs/proof.gpr");
      Files.Include ("docs/bindings.txt");
      Files.Include ("movies_implementation_plan.md");
      Files.Include ("alire/alire.lock");
      Files.Include ("tests/alire/alire.lock");
      Files.Include ("tools/alire/alire.lock");
      --  Alire resolves transitive local pins in the application lock as well.
      Ada.Text_IO.Open (Lock, Ada.Text_IO.In_File, "alire/alire.lock");
      while not Ada.Text_IO.End_Of_File (Lock) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (Lock);
         begin
            if Ada.Strings.Fixed.Index (Line, Prefix) = 1 and then Line (Line'Last) = '"' then
               Project (Line (Key'Length + 1 .. Line'Last - 1));
            end if;
         end;
      end loop;
      Ada.Text_IO.Close (Lock);
      for Path of Files loop
         H.Update (Context, Path & ASCII.NUL & H.Digest (F.Read_Raw_File (Path)) & ASCII.LF);
      end loop;
      return H.Digest (Context);
   end Fingerprint;

   procedure Record_Run (Artifact, Before : String) is
      Hash : constant String := H.Digest (F.Read_Raw_File (Artifact));
   begin
      if Before /= Fingerprint then
         raise Program_Error with "verification inputs changed during " & Artifact;
      end if;
      F.Write_Raw_File (Artifact & ".inputs", Before & ASCII.LF & Hash & ASCII.LF);
   end Record_Run;

   function Current (Artifact, Inputs, Hash : String) return Boolean is
     (F.File_Exists (Artifact & ".inputs") and then
        F.Read_Raw_File (Artifact & ".inputs") = Inputs & ASCII.LF & Hash & ASCII.LF);
end Evidence_Inputs;
