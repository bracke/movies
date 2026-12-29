with Ada.Command_Line;
with Project_Tools.Processes; use Project_Tools.Processes;
with Project_Tools.Release_Checks;

--  Check required inputs from the project root and reject an incomplete release.
procedure Release_Check is
   Check : constant Project_Tools.Release_Checks.Checker := Project_Tools.Release_Checks.Create (".");
begin
   Check.Require_File ("docs/TESTING.md");
   Check.Require_File ("docs/SECURITY.md");
   Check.Require_File ("docs/ARCHITECTURE.md");
   Check.Require_File ("docs/STATE_FORMAT.md");
   Check.Require_File ("docs/FORMAT_SUPPORT.md");
   Check.Require_File ("docs/SPARK.md");
   Check.Require_File ("tests/fixtures/MANIFEST.md");
   Check.Require_File ("../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv");
   Check.Require_File ("share/catalogs/movies.catalog");
   Check.Require_File ("share/metainfo/org.movies.localplayer.metainfo.xml");
   Check.Require_File ("share/applications/movies.desktop");
   Check.Require_File ("share/icons/hicolor/scalable/apps/org.movies.localplayer.svg");
   Check.Require_File ("packaging/movies.icns");
   Check.Require_File ("packaging/movies.ico");
   Check.Require_File ("packaging/movies.rc");
   Check.Require_File ("LICENSE");
   Run ("source and bindings", ".", "tools/bin/check_all", Argument_Vectors.Empty_Vector);
   if Run_Status ("evidence", ".", "tools/bin/release_report", Arguments ([Argument ("--check")])) /= 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Release_Check;
