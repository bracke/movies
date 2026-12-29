with Fixture_Evidence;
with Test_Evidence;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Containers.Indefinite_Ordered_Sets;
with Ada.Strings.Fixed;
with Project_Tools.Processes;
with Project_Tools.Ada_Source;
with Project_Tools.AUnit_Checks;
with Project_Tools.Files; use Project_Tools.Files;
with Project_Tools.Text;

--  Run from the repository root.
procedure Check_All is
   Suite : constant String := "tests/src/movies_tests.adb";
   Tests : constant String := Read_Raw_File (Suite);
   procedure Verify_Parser is
      Sample : constant String := "S.Add_Test (Caller.Create (""example"", Example'Access));";
      LF : constant Character := ASCII.LF;
      Summary : constant String := "Total Tests Run: 1" & LF & "Successful Tests: 1" & LF &
        "Failed Assertions: 0" & LF & "Unexpected Errors: 0" & LF & "[alr test] Test completed SUCCESSFULLY";
      Good : constant String := "OK example" & ASCII.CR & LF & Summary;
   begin
      if not Test_Evidence (Sample, Good) or else Test_Evidence ("", "") or else
        Test_Evidence (Sample, Summary) or else Test_Evidence (Sample, "OK other" & LF & Summary) or else
        Test_Evidence (Sample, "SKIP example" & LF & Good) or else Test_Evidence (Sample, Good & LF & Good) or else
        Test_Evidence (Sample, Good (1 .. Good'Last - 1)) or else
        Test_Evidence (Sample, Ada.Strings.Fixed.Overwrite
          (Good, Ada.Strings.Fixed.Index (Good, "Errors: 0"), "Errors: 1"))
      then
         raise Program_Error with "AUnit result verification regression";
      end if;
   end Verify_Parser;

   procedure Catalogues is
      package Sets is new Ada.Containers.Indefinite_Ordered_Sets (String);
      subtype Code is String (1 .. 2);
      Languages : constant array (Positive range <>) of Code :=
        ["en", "da", "de", "ar", "es", "fa", "fi", "fr", "he", "it", "nb", "nl", "pt", "sv", "ur", "yi"];
      Seen, Keys : Sets.Set;
      File : Ada.Text_IO.File_Type;
      function Complete (Key : String) return Boolean is
        (for all Tag of Languages => Seen.Contains (Tag & Key));
   begin
      Seen.Insert ("en.help");
      if Complete (".help") then
         raise Program_Error with "incomplete catalogue accepted";
      end if;
      Seen.Clear;
      Ada.Text_IO.Open (File, Ada.Text_IO.In_File, "share/catalogs/movies.catalog");
      while not Ada.Text_IO.End_Of_File (File) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (File);
            Mark : constant Natural := Ada.Strings.Fixed.Index (Line, " = ");
         begin
            if Line /= "default_locale = en" and then Line /= "" then
               if Mark < 5 or else Mark + 2 >= Line'Last or else Line (3) /= '.'
                 or else (for all Tag of Languages => Tag /= Line (1 .. 2))
               then
                  raise Program_Error with "invalid catalogue entry " & Line;
               elsif (for some C of Line (Mark + 3 .. Line'Last) => C in '{' | '}') then
                  raise Program_Error with "unexpected message argument for " & Line (1 .. Mark - 1);
               elsif Seen.Contains (Line (1 .. Mark - 1)) then
                  raise Program_Error with "duplicate translation for " & Line (1 .. Mark - 1);
               end if;
               Seen.Insert (Line (1 .. Mark - 1));
               Keys.Include (Line (3 .. Mark - 1));
            end if;
         end;
      end loop;
      Ada.Text_IO.Close (File);
      for Key of Keys loop
         if not Complete (Key) then
            raise Program_Error with "incomplete translations for " & Key;
         end if;
      end loop;
   end Catalogues;

   function Current_Table (Generated, Stored : String) return Boolean is
     (Generated'Length > 0 and then Generated = Stored);

   procedure Bindings is
      use Project_Tools.Processes;
      Output : Ada.Strings.Unbounded.Unbounded_String;
   begin
      Run ("formats", ".", "bin/movies", Arguments ([Argument ("--formats")]), Output, Quiet => True);
      if not Current_Table (Ada.Strings.Unbounded.To_String (Output), Read_Raw_File ("docs/bindings.txt")) then
         raise Program_Error with "regenerate docs/bindings.txt with bin/movies --formats";
      end if;
   end Bindings;
   procedure Check (Folder : String) is
   begin
      for Name of List_Tree (Folder, "*.ad?") loop
         declare
            Path : constant String := Ada.Strings.Unbounded.To_String (Name);
            Column : Natural := 0;
         begin
            for C of Read_Raw_File (Path) loop
               Column := (if C = ASCII.LF then 0 else Column + 1);
               if Column > 120 or C = ASCII.HT then
                  raise Program_Error with Path & " source width or tab";
               end if;
            end loop;
            if Path (Path'Last - 3 .. Path'Last) = ".ads" then
               Require_Contains (Path, "--  @summary", "missing GNATdoc summary");
               Project_Tools.Ada_Source.Require_Public_GNATdoc_Tags (Path);
            end if;
         end;
      end loop;
   end Check;
begin
   Check ("src");
   Check ("tests/src");
   Check ("tools/src");
   Check ("tools/bench");
   Require_Contains ("alire.toml", "movies_tests", "missing root test action");
   Require_Contains ("share/catalogs/movies.catalog", "en.help =", "missing catalogue");
   Verify_Parser;
   if not Fixture_Evidence ("tests/fixtures/MANIFEST.md",
                            Suite_Only => Project_Tools.Processes.Has_Argument ("--suite-fixtures")) or else
     Fixture_Evidence ("tests/fixtures/MANIFEST.md", "obj/absent-fixtures/")
   then
      raise Program_Error with "missing fixture or digest mismatch";
   end if;
   if Project_Tools.Processes.Has_Argument ("--require-soak") and then
     not Fixture_Evidence ("tests/fixtures/MANIFEST.md", Generated => "obj/soak.avi")
   then
      raise Program_Error with "unexpected soak fixture";
   end if;
   if Current_Table ("generated", "stale") then
      raise Program_Error with "release resource verification regression";
   end if;
   Catalogues;
   Bindings;
   Require_Contains (Suite, "Test_Runner_With_Status", "test result discarded");
   if Project_Tools.AUnit_Checks.Assertion_Count (Tests) = 0 or else
     Project_Tools.Text.Count (Tests, "S.Add_Test (Caller.Create") /=
       Project_Tools.Text.Count (Tests, "(T : in out Context)")
   then
      raise Program_Error with "missing assertions or registration";
   end if;
   if Project_Tools.Processes.Has_Argument ("--require-tests") and then
     not Test_Evidence (Tests, Read_Raw_File ("alire/alr_test_local.log"))
   then
      raise Program_Error with "incomplete AUnit evidence";
   end if;
   Ada.Text_IO.Put_Line ("PASS");
end Check_All;
