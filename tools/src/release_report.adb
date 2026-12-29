with Evidence_Inputs;
with Fixture_Evidence;
with Test_Evidence;
with Ada.Characters.Handling;
with Ada.Strings.Unbounded;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Text_IO;
with GNAT.SHA256;
with Movies_Tools_Config;
with Project_Tools.Files;
with Project_Tools.Gcov;
with Project_Tools.Processes;

--  Summarize local artifacts. A missing measurement is never a successful gate.
procedure Release_Report is
   package F renames Project_Tools.Files;
   package G renames Project_Tools.Gcov;
   package IO renames Ada.Text_IO;
   File : IO.File_Type;
   Path : constant String := "obj/release.tsv";
   Blocked : Boolean := False;
   Inputs : constant String := Evidence_Inputs.Fingerprint;
   Tab : constant Character := ASCII.HT;
   procedure Gate (Name, Command, Artifact, Reason : String; Passed : Boolean) is
      Hash : constant String := (if F.File_Exists (Artifact) then GNAT.SHA256.Digest (F.Read_Raw_File (Artifact))
                                 else "-");
      Fresh : constant Boolean := Name not in "AUnit" | "API" | "GNATprove" | "coverage"
        or else Evidence_Inputs.Current (Artifact, Inputs, Hash);
      OK : constant Boolean := Passed and Hash /= "-" and Fresh;
   begin
      IO.Put_Line (File, Name & Tab & (if OK then "PASS" else "BLOCKED") & Tab &
                   Movies_Tools_Config.Alire_Host_OS & Tab & Command & Tab & Artifact & Tab & Hash & Tab &
                   (if Fresh then Reason else "missing or stale input or output digest"));
      Blocked := Blocked or not OK;
   end Gate;

   function Meets_Target (Result : G.Coverage_Summary) return Boolean is
     (G.Total_Lines (Result) > 0 and G.Percent_Basis_Points (Result) >= 9_000);

   function Proven (Report : String) return Boolean is
      use Ada.Strings.Fixed;
      Start : constant Natural := Index (Report, ASCII.LF & "Total ");
      Stop : constant Natural := (if Start = 0 then 0 else Index (Report (Start + 1 .. Report'Last), "" & ASCII.LF));
      Line : constant String := Trim (Report (Start + 1 .. Stop - 1), Ada.Strings.Both);
      function Complete (Name, Checks : String) return Boolean is
         First : constant Natural := Index (Report, "  Movies.Timeline." & Name & " at ");
         Last : constant Natural :=
           (if First = 0 then 0 else Index (Report (First .. Report'Last), "" & ASCII.LF));
      begin
         return First > 0 and then Last > First and then Index (Report (First .. Last),
           "(0 errors, 0 checks, 0 warnings and 0 pragma Assume statements) and proved (" & Checks & " checks)") > 0;
      end Complete;
   begin
      return Count (Report, ASCII.LF & "Total ") = 1 and then Line'Length >= 6
        and then Line (Line'Last) = '.' and then Count (Line, ".") = 2
        and then Index (Line, "27 ") > 0 and then Index (Line, "25 (93%)") > 0
        and then Complete ("Scale", "21") and then Complete ("Shift", "4");
   end Proven;

   procedure Proof is
      Name : constant String := "obj/proof/gnatprove/gnatprove.out";
   begin
      Gate ("GNATprove", "gnatprove -P docs/proof.gpr -j4 --level=2 --report=all", Name,
            "timeline flow and proof checks", F.File_Exists (Name) and then Proven (F.Read_Raw_File (Name)));
   end Proof;

   procedure Coverage is
      Name : constant String := "obj/coverage.txt";
      Raw : constant String := (if F.File_Exists (Name) then F.Read_Raw_File (Name) else "");
      Last : constant Natural := Ada.Strings.Fixed.Index (Raw, ASCII.LF & "Lines executed:", Ada.Strings.Backward);
      Result : constant G.Coverage_Summary :=
        G.Parse_Lines_Executed_Output (Raw (1 .. Last), Ada.Directories.Current_Directory & "/src/");
   begin
      Gate ("coverage", "tools/bin/check_coverage --live", Name, G.Percent_Image (Result) & " required 90%",
            Meets_Target (Result));
   end Coverage;

   function Accepted (Content, Id : String) return Boolean is
      use Ada.Strings.Fixed;
      Lines : constant String := ASCII.LF & Content & ASCII.LF;
      Header : constant String := ASCII.LF & "Accepted version " & Movies_Tools_Config.Crate_Version;
      Build : constant String := ASCII.LF & "Accepted inputs " & Inputs;
      Marker : constant String := ASCII.LF & Id & " PASS ";
      First : constant Natural := Index (Lines, Marker);
   begin
      return (Index (Lines, Header & ASCII.LF) > 0 or else Index (Lines, Header & ASCII.CR & ASCII.LF) > 0)
        and then (Index (Lines, Build & ASCII.LF) > 0 or else Index (Lines, Build & ASCII.CR & ASCII.LF) > 0)
        and then First > 0 and then Lines (First + Marker'Length) not in ' ' | ASCII.CR | ASCII.LF
        and then Count (Lines, ASCII.LF & Id & " ") = 1;
   end Accepted;

   procedure Review (Id, Command, Name, Requirement : String) is
      Report : constant String := "docs/" & Name & ".md";
      Found : constant Boolean := F.File_Exists (Report) and then Accepted (F.Read_Raw_File (Report), Id);
   begin
      Gate (Id, Command, Report, (if Found then "review recorded" else "stale or " & Requirement), Found);
   end Review;

   procedure Milestones is
      function Number (N : Natural) return String is (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Both));
   begin
      for M in 0 .. 19 loop
         for A in 1 .. (case M is when 13 | 19 => 6, when 14 => 4, when others => 5) loop
            Review ("M" & Number (M) & "-A" & Number (A), "tools/bin/release_check", "MILESTONE_ACCEPTANCE",
                    "missing reviewed acceptance evidence");
         end loop;
      end loop;
   end Milestones;

   procedure Generate_API is
      use Project_Tools.Processes;
      package U renames Ada.Strings.Unbounded;
      function "+" (S : String) return Unbounded_String renames Argument;
      Result : constant Captured_Process := Capture_Command
        (Locate_Command ("alr"), Arguments
           ([+"-n", +"exec", +"--", +"gnatdoc", +"-P", +"docs/api.gpr", +"--generate", +"public",
             +"--style", +"leading", +"--warnings", +"-O", +"obj/api"]), Err_To_Out => True);
      Diagnostics : constant String := U.To_String (Result.Output);
      Index_Path : constant String := "obj/api/index.html";

      procedure Check_Units (Folder, HTML : String) is
      begin
         for Source of F.List_Tree (Folder, "*.ads") loop
            --  GNAT names a child unit with a hyphen in place of each dot.
            declare
               Name : String := Ada.Directories.Base_Name (U.To_String (Source));
            begin
               for C of Name loop
                  if C = '-' then
                     C := '.';
                  end if;
               end loop;
               if Ada.Strings.Fixed.Index (HTML, ">" & Name & "</a>") = 0 then
                  raise Program_Error with "GNATdoc index missing " & Name;
               end if;
            end;
         end loop;
      end Check_Units;
   begin
      IO.Put (Diagnostics);
      --  GNATdoc can return success after warning about undocumented entities or ignoring a source.
      if Result.Status /= 0 or else Ada.Strings.Fixed.Index (Diagnostics, "is not documented") /= 0
        or else Ada.Strings.Fixed.Index (Diagnostics, "ignore file due to missing dependencies") /= 0
      then
         raise Program_Error with "incomplete GNATdoc output";
      end if;
      declare
         HTML : constant String := Ada.Characters.Handling.To_Lower (F.Read_Raw_File (Index_Path));
      begin
         Check_Units ("src", HTML);
         Check_Units ("tools/src", HTML);
      end;
      Evidence_Inputs.Record_Run (Index_Path, Inputs);
   end Generate_API;

   Log : constant String := "alire/alr_test_local.log";
begin
   IO.Put_Line ("Build inputs " & Inputs);
   if Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument (1) in
     "--tests" | "--proof" | "--api"
   then
      declare
         use Project_Tools.Processes;
         function "+" (S : String) return Unbounded_String renames Argument;
         Mode : constant String := Ada.Command_Line.Argument (1);
      begin
         if Mode = "--tests" then
            Run ("AUnit", ".", Locate_Command ("alr"), Arguments ([+"-n", +"test"]));
            Evidence_Inputs.Record_Run (Log, Inputs);
         elsif Mode = "--api" then
            Generate_API;
         else
            Run ("proof", ".", Locate_Command ("gnatprove"), Arguments
                 ([+"-P", +"docs/proof.gpr", +"-j4", +"--level=2", +"--report=all"]));
            Evidence_Inputs.Record_Run ("obj/proof/gnatprove/gnatprove.out", Inputs);
         end if;
         return;
      end;
   end if;
   if Project_Tools.Processes.Has_Argument ("--self-test") then
      declare
         Prefix : constant String := "File '/src/example.adb'" & ASCII.LF & "Lines executed:";
         Suffix : constant String := "% of 100" & ASCII.LF;
         Header : constant String := "Accepted version " & Movies_Tools_Config.Crate_Version & ASCII.LF &
           "Accepted inputs " & Inputs & ASCII.LF;
      begin
         if Meets_Target (G.Parse_Lines_Executed_Output (Prefix & "89.00" & Suffix, "/src/")) or else
           not Meets_Target (G.Parse_Lines_Executed_Output (Prefix & "90.00" & Suffix, "/src/")) or else
           Accepted (Header & "macOS SKIP", "macOS") or else Accepted (Header & "macOS PASS ", "macOS") or else
           Accepted (Header & "macOS PASS test" & ASCII.LF & "macOS SKIP", "macOS") or else
           Accepted (Header (1 .. Header'Last - 3) & ASCII.LF & "macOS PASS test", "macOS") or else
           not Accepted (Header & "macOS PASS test", "macOS")
         then
            raise Program_Error with "release evidence regression";
         end if;
         IO.Put_Line ("PASS");
         return;
      end;
   end if;
   IO.Create (File, IO.Out_File, Path);
   IO.Put_Line (File, "id" & Tab & "status" & Tab & "platform" & Tab & "command" & Tab &
                "artifact" & Tab & "sha256" & Tab & "reason");
   Coverage;
   Proof;
   Gate ("AUnit", "alr -n test", Log, "latest local test log",
         F.File_Exists (Log) and then Test_Evidence (F.Read_Raw_File ("tests/src/movies_tests.adb"),
                                                     F.Read_Raw_File (Log)));
   Gate ("API", "gnatdoc -P docs/api.gpr", "obj/api/index.html", "generated public API index", True);
   Gate ("fixture", "tools/bin/check_all", "tests/fixtures/MANIFEST.md", "verify upstream SHA-256",
         Fixture_Evidence ("tests/fixtures/MANIFEST.md"));
   Review ("playback", "tools/bin/playback_probe obj/soak.avi --soak", "PLAYBACK_ACCEPTANCE",
           "missing sustained A/V offset and frame timing measurements");
   Review ("Linux", "tools/bin/check_install Linux", "INSTALL_ACCEPTANCE", "missing Linux evidence");
   Review ("Windows", "tools/bin/check_install Windows", "INSTALL_ACCEPTANCE", "missing Windows evidence");
   Review ("macOS", "tools/bin/check_install macOS", "INSTALL_ACCEPTANCE", "missing macOS evidence");
   Milestones;
   IO.Close (File);
   IO.Put_Line (Path & (if Blocked then " BLOCKED" else " PASS"));
   if Project_Tools.Processes.Has_Argument ("--check") and Blocked then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Release_Report;
