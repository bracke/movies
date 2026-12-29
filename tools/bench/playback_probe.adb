with Ada.Command_Line;
with Ada.Real_Time; use Ada.Real_Time;
with Ada.Text_IO; use Ada.Text_IO;
with Movies.Media;
with Videolib.Frames;
with Videolib.Players;
with Videolib.Seeking;
with Videolib.Timestamps;

--  Observe the real integrated player without a swapchain. A sample is taken
--  after each render so video delay during conversion is included.
procedure Playback_Probe is
   package V renames Videolib;
   use type V.Status_Code, V.Players.Player_State, V.Tick;
   Source : constant String := Ada.Command_Line.Argument (1);
   Mode : constant String := (if Ada.Command_Line.Argument_Count = 2 then Ada.Command_Line.Argument (2) else "");
   Expected : constant Natural := (if Mode = "--soak" then 45_000 elsif Mode = "--short" then 75 else 0);
   Player : V.Players.Player;
   Frame : V.Frames.Frame;
   Status : V.Status_Code;
   Result : Movies.Media.Picture;
   Index, Previous, Count, Missed, Heard : Natural := 0;
   Start, Before : Time;
   Peak : Duration := 0.0;
   Peak_Offset : Long_Long_Integer := 0;
   Ended : Boolean;
   Timing_OK : Boolean := True;
   Elapsed : Duration;
   CSV : File_Type;
begin
   if Ada.Command_Line.Argument_Count > 2 or else Mode not in "" | "--short" | "--soak" then
      raise Constraint_Error with "playback_probe FILE [--short|--soak]";
   end if;
   if Expected > 0 then
      Create (CSV, Out_File, "obj/playback.csv");
      Set_Output (CSV);
   end if;
   if not Movies.Media.Regular (Source) then
      raise Constraint_Error with "expected a local file";
   end if;
   Start := Clock;
   Player.Play_File (Source, Status, Bounds => Movies.Media.Bounds, Name_Shown => "Movies probe");
   if Status /= V.Ok then
      raise Program_Error with Status'Image;
   end if;
   Put_Line ("serial,elapsed_s,render_s,video_ns,audio_ns,audio_minus_video_ns");
   loop
      Ended := Player.State = V.Players.Ended;
      exit when Clock - Start > Seconds (if Mode = "--short" then 8 else 1_830) or else Player.State = V.Players.Failed;
      Player.Current_Frame (Frame, Index);
      if Index /= Previous and then not Frame.Is_Null then
         Before := Clock;
         Movies.Media.Present (Frame, Result, Status);
         exit when Status /= V.Ok;
         declare
            Now : constant Time := Clock;
            Cost : constant Duration := To_Duration (Now - Before);
            Video : constant V.Timestamps.Timestamp := V.Seeking.Frame_Time (Frame);
            Audio : constant V.Timestamps.Timestamp := Player.Audio_Position;
         begin
            Peak := Duration'Max (Peak, Cost);
            Missed := Missed + Natural'Max (0, Index - Previous - 1);
            Count := Count + 1;
            Previous := Index;
            if Expected > 0 then
               Timing_OK := Timing_OK and Video.Known and Video.Value = V.Tick (Count - 1) * 40_000_000;
            end if;
            Put (Index'Image & "," & To_Duration (Now - Start)'Image & "," & Cost'Image & "," &
                 (if Video.Known then Video.Value'Image else "") & ",");
            if Video.Known and then Audio.Known and then Video.Value >= 0 and then Audio.Value >= 0 then
               declare
                  Difference : constant Long_Long_Integer := Long_Long_Integer (Audio.Value - Video.Value);
               begin
                  Heard := Heard + 1;
                  Peak_Offset := Long_Long_Integer'Max (Peak_Offset, abs Difference);
                  Put_Line (Audio.Value'Image & "," & Difference'Image);
               end;
            else
               Put_Line (",");
            end if;
         end;
      elsif Ended then
         exit;
      else
         delay 0.001;
      end if;
   end loop;
   Player.Stop;
   Elapsed := To_Duration (Clock - Start);
   if Expected > 0 then
      Set_Output (Standard_Output);
      Close (CSV);
      Timing_OK := Timing_OK and Count = Expected and Missed = 0 and Heard >= Count - 1
        and Peak_Offset <= 80_000_000 and abs (Elapsed - Duration (Expected) / 25) <= 1.0;
   end if;
   Put_Line (Standard_Error, "elapsed seconds" & Elapsed'Image & " frames" & Count'Image &
             " missed publications" & Missed'Image &
             " max render seconds" & Peak'Image & " audio samples" & Heard'Image &
             " peak absolute offset ns" & (if Heard = 0 then " unknown" else Peak_Offset'Image));
   if Count = 0 or else Status /= V.Ok or else not Ended or else not Timing_OK then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Playback_Probe;
