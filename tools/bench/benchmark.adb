with Ada.Command_Line;
with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO; use Ada.Text_IO;
with Guikit.Shared_Bytes;
with Imagelib;
with Movies.Media;
with Videolib.Frames;
with Videolib.Playback;
with Videolib.Readers;
with Videolib.Rendering;
with Videolib.Seeking;

--  Single-session latency samples. No sound device, swapchain or GUI scheduling.
procedure Benchmark is
   use type Videolib.Status_Code;
   Path : constant String :=
     (if Ada.Command_Line.Argument_Count = 0 then "../videolib/tests/fixtures/benchmark/mjpeg_synthetic_1080p.avi"
      else Ada.Command_Line.Argument (1));
   Session : Videolib.Playback.Session;
   Frame : Videolib.Frames.Frame;
   Image : Imagelib.Image;
   Report : Videolib.Rendering.Render_Report;
   Status : Videolib.Status_Code;
   Start : Time;
   procedure Sample (Label : String) is
      Elapsed : constant Duration := To_Duration (Clock - Start);
   begin
      if Status /= Videolib.Ok then
         raise Program_Error with Label & Status'Image;
      end if;
      Put_Line (Label & "," & Elapsed'Image);
      Start := Clock;
   end Sample;
begin
   if not Movies.Media.Regular (Path) then
      raise Constraint_Error with "expected a local fixture";
   end if;
   Put_Line ("operation,seconds");
   Start := Clock;
   Videolib.Playback.Open_File (Session, Path, Status, Bounds => Movies.Media.Bounds);
   Sample ("open");
   for I in 1 .. 5 loop
      Videolib.Playback.Seek (Session, 0, Videolib.Readers.Exact_At_Or_After, Frame, Status);
      Sample ("seek_and_decode");
      Videolib.Rendering.Render (Frame, Image, Report, Status, Movies.Media.Options, Movies.Media.Bounds);
      Sample ("render");
      declare
         Picture : constant Movies.Media.Picture := Movies.Media.Share (Image);
      begin
         if Picture.Width /= Image.Width or else not Videolib.Seeking.Frame_Time (Frame).Known then
            raise Program_Error;
         end if;
         Sample ("share");
         declare
            Direct : Movies.Media.Picture;
            use type Guikit.Shared_Bytes.Bytes;
         begin
            Movies.Media.Present (Frame, Direct, Status);
            Sample ("direct");
            if Direct.Pixels /= Picture.Pixels then
               raise Program_Error with "direct render differs";
            end if;
         end;
      end;
      Start := Clock;
   end loop;
   Videolib.Playback.Close (Session);
   Sample ("close");
end Benchmark;
