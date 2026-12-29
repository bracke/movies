with Movies_Tools_Config;
with Evidence_Inputs;
with Fixture_Evidence;
with Ada.Command_Line;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Project_Tools.Files;
with Project_Tools.JSON;
with Project_Tools.Gcov;
with Project_Tools.Processes; use Project_Tools.Processes;

--  Measure only application sources using the selected GNAT toolchain.
procedure Check_Coverage is
   use Project_Tools.Gcov;
   package U renames Ada.Strings.Unbounded;
   Folder : constant String := "obj/development/on";
   Command : constant String := Locate_Command ("alr");
   Measure : Argument_Vectors.Vector := Arguments
     ([Argument ("exec"), Argument ("--"), Argument ("gcov"), Argument ("-n")]);
   Log : Unbounded_String;
   Errors : Natural := 0;
   Project : constant String := Ada.Environment_Variables.Value ("MOVIES_QUALITY_PROJECT", "");
   function Linux (Host : String) return Boolean is (Host = "linux");
   Live : constant Boolean := Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument (1) = "--live";

   function Identification return String is
      Plan : Unbounded_String;
   begin
      if Project = "" then
         return "";
      end if;
      Run ("quality inventory", ".", "../ada_quality/bin/ada-quality",
           Arguments ([Argument ("check"), Argument ("--project"), Argument (Project),
                       Argument ("--dry-run"), Argument ("--json")]), Plan);
      declare
         function Field (Key : String) return String is
           (Project_Tools.JSON.Field_Value (U.To_String (Plan), Key));
         Source : constant String := Field ("source_fingerprint");
         Tools : constant String := Field ("toolchain_fingerprint");
      begin
         if Field ("kind") /= "check-plan" or else Field ("path") /= Ada.Directories.Current_Directory or else
           Source = "" or else Tools = ""
         then
            raise Program_Error with "quality inventory does not identify this checkout";
         end if;
         return "source_fingerprint=" & Source & ASCII.LF & "toolchain_fingerprint=" & Tools & ASCII.LF;
      end;
   end Identification;

   procedure Inventory is
      use Ada.Directories;
   begin
      for Path of Project_Tools.Files.List_Tree ("src", "*.ad?") loop
         declare
            Name : constant String := Full_Name (U.To_String (Path));
            Unit : constant String := Simple_Name (Name);
         begin
            --  These two declaration-only specs have no executable lines.
            if Unit not in "movies.ads" | "movies-localization.ads"
              and then U.Index (Log, "File '" & Name & "'") = 0
            then
               raise Program_Error with "missing gcov unit " & Name;
            end if;
         end;
      end loop;
   end Inventory;
   Before : U.Unbounded_String;
   Inputs : constant String := (if Live then Evidence_Inputs.Fingerprint else "");

begin
   Ada.Environment_Variables.Set ("MOVIES_COVERAGE", "on");
   Ada.Environment_Variables.Set ("LC_ALL", "C");
   if Project /= "" and then not Live then
      raise Program_Error with "quality publication requires --live";
   end if;
   Before := U.To_Unbounded_String (Identification);
   if Ada.Directories.Exists (Folder) then
      for Path of Project_Tools.Files.List_Tree (Folder, "*.gcda") loop
         Ada.Directories.Delete_File (U.To_String (Path));
      end loop;
   end if;
   Run ("build", ".", Command, Arguments ([Argument ("-n"), Argument ("build")]));
   Run ("AUnit", ".", Command, Arguments ([Argument ("-n"), Argument ("test")]));
   Run ("CLI", ".", "bin/movies", Arguments ([Argument ("--headless-smoke")]));
   Run ("version", ".", "bin/movies", Arguments ([Argument ("--version")]));
   Run ("help", ".", "bin/movies", Arguments ([Argument ("--help")]));
   Run ("bindings", ".", "bin/movies", Arguments ([Argument ("--formats")]), Log, Quiet => True);
   if U.To_String (Log) /= Project_Tools.Files.Read_Raw_File ("docs/bindings.txt") then
      raise Program_Error with "stale binding table";
   end if;
   if Run_Status ("unknown option", ".", "bin/movies", Arguments ([Argument ("--invalid")])) /= 1
     or else Run_Status ("no input", ".", "bin/movies", Arguments ([Argument ("--headless-gui")])) /= 1
     or else Run_Status ("URL", ".", "bin/movies",
                         Arguments ([Argument ("--headless-gui"), Argument ("https://example.invalid/x.mkv")])) /= 1
     or else Run_Status ("missing file", ".", "bin/movies",
                         Arguments ([Argument ("--headless-gui"), Argument ("--"), Argument ("-missing.mkv")])) /= 1
     or else Run_Status ("bad media", ".", "bin/movies",
                         Arguments ([Argument ("--headless-gui"), Argument ("alire.toml")])) /= 1
   then
      raise Program_Error with "CLI accepted invalid input";
   end if;
   Run ("frame", ".", "bin/movies", Arguments
        ([Argument ("--headless-gui"), Argument ("../videolib/tests/fixtures/generated/gif_disposal_12x8.gif")]));
   Run ("chapters", ".", "bin/movies", Arguments
        ([Argument ("--no-resume"), Argument ("--headless-gui"), Argument ("--"),
          Argument ("../videolib/tests/fixtures/generated/mkv_raw_laced_8x6.mkv")]));
   if Run_Status ("paused smoke", ".", "bin/movies", Arguments
                  ([Argument ("--paused"), Argument ("--audio-smoke"), Argument ("alire.toml")])) /= 1
     or else Run_Status ("missing audio", ".", "bin/movies", Arguments
                         ([Argument ("--audio-smoke"), Argument ("missing.avi")])) /= 1
   then
      raise Program_Error with "bad audio probe accepted";
   end if;
   if Run_Status ("overlong path", ".", "bin/movies",
                  Arguments ([Argument ("--headless-gui"), Argument (String'(1 .. 4_097 => 'a'))])) /= 1
   then
      raise Program_Error with "CLI accepted an overlong input path";
   end if;
   if Live then
      declare
         Clip : constant String := "../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv";
      begin
         if Linux (Movies_Tools_Config.Alire_Host_OS) then
            --  Distinguish an unavailable display in probe mode from a normal launch failure.
            if Run_Status ("missing display probe", ".", "/usr/bin/env",
                           Arguments ([Argument ("-u"), Argument ("DISPLAY"), Argument ("-u"),
                                       Argument ("WAYLAND_DISPLAY"), Argument ("bin/movies"),
                                       Argument ("--live-smoke"), Argument (Clip)])) /= 77
              or else Run_Status ("missing display launch", ".", "/usr/bin/env",
                                  Arguments ([Argument ("-u"), Argument ("DISPLAY"), Argument ("-u"),
                                              Argument ("WAYLAND_DISPLAY"), Argument ("bin/movies"),
                                              Argument ("--no-resume"), Argument (Clip)])) /= 1
            then
               raise Program_Error with "unexpected exit status without a display";
            end if;
         end if;
         Run ("audio", ".", "bin/movies", Arguments ([Argument ("--audio-smoke"), Argument (Clip)]));
         Run ("Vulkan", ".", "bin/movies", Arguments ([Argument ("--live-smoke"), Argument (Clip)]));
         Run ("probe build", ".", Command, Arguments
              ([Argument ("-n"), Argument ("exec"), Argument ("--"), Argument ("gprbuild"), Argument ("-p"),
                Argument ("-P"), Argument ("tools/benchmark.gpr"), Argument ("track_fixture.adb"),
                Argument ("window_probe.adb"), Argument ("soak_fixture.adb"), Argument ("transition_probe.adb")]));
         if not Ada.Directories.Exists ("obj/multitrack.mkv") then
            Run ("track fixture", ".", "tools/bin/track_fixture", Argument_Vectors.Empty_Vector);
         end if;
         if not Fixture_Evidence ("tests/fixtures/MANIFEST.md", Generated => "obj/multitrack.mkv") then
            raise Program_Error with "unexpected track fixture";
         end if;
         Run ("track controls", ".", "bin/movies",
              Arguments ([Argument ("--live-smoke"), Argument ("obj/multitrack.mkv")]));
         if not Ada.Directories.Exists ("obj/short.avi") then
            Run ("short fixture", ".", "tools/bin/soak_fixture", Arguments ([Argument ("--short")]));
         end if;
         if not Fixture_Evidence ("tests/fixtures/MANIFEST.md", Generated => "obj/short.avi") then
            raise Program_Error with "unexpected window fixture";
         end if;
         --  Keep the short device-switch smoke on the default buffer. Only the timing probes
         --  need the extra queue space configured for the hosted virtual sound server.
         if Ada.Environment_Variables.Exists ("MOVIES_TIMING_LATENCY_MSEC") then
            Ada.Environment_Variables.Set
              ("PULSE_LATENCY_MSEC", Ada.Environment_Variables.Value ("MOVIES_TIMING_LATENCY_MSEC"));
         end if;
         Run ("transitions", ".", "tools/bin/transition_probe", Argument_Vectors.Empty_Vector);
         Run ("window timing", ".", "tools/bin/window_probe", Arguments ([Argument ("--short")]));
      end;
   end if;
   for Path of Project_Tools.Files.List_Tree (Folder, "movies*.gcno") loop
      if Ada.Directories.Simple_Name (U.To_String (Path)) /= "movies.gcno" then
         Measure.Append (Argument (U.To_String (Path)));
      end if;
   end loop;
   Run ("gcov", ".", Command, Measure, Log);
   Inventory;
   Project_Tools.Files.Write_Text_File ("obj/coverage.txt", U.To_String (Log));
   declare
      Last : constant Positive := U.Index (Log, ASCII.LF & "Lines executed:", Ada.Strings.Backward);
      Summary : constant Coverage_Summary :=
        Parse_Lines_Executed_Output (U.Slice (Log, 1, Last), Ada.Directories.Current_Directory & "/src/");
   begin
      Ada.Text_IO.Put_Line (Percent_Image (Summary)
                            & Covered_Lines (Summary)'Image & "/" & Total_Lines (Summary)'Image);
      Require_Minimum_Line_Coverage (Errors, Summary, 9_000, 1);
      if Project /= "" then
         if Identification /= U.To_String (Before) then
            raise Program_Error with "source or toolchain changed during coverage";
         end if;
         Ada.Directories.Create_Path ("coverage");
         Project_Tools.Files.Write_Text_File
           ("coverage/gcov-summary.txt",
            "covered=" & Covered_Lines (Summary)'Image & ASCII.LF & "total=" & Total_Lines (Summary)'Image & ASCII.LF &
            "complete=true" & ASCII.LF & "inventory=gcov-production-lines-v3" & ASCII.LF & U.To_String (Before));
      end if;
      if Live and Errors = 0 then
         Evidence_Inputs.Record_Run ("obj/coverage.txt", Inputs);
         Evidence_Inputs.Record_Run ("alire/alr_test_local.log", Inputs);
      end if;
      if Errors > 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end;
end Check_Coverage;
