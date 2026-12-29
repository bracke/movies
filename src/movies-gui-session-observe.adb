separate (Movies.GUI.Session)
procedure Observe is
   S : Snapshot renames Model.Status;
   Held : constant Guikit.Device_Memory.Amount := Guikit.Device_Memory.Used;
   Cost : constant Duration := To_Duration (Clock - Submitting);
   Elapsed : constant Duration := To_Duration (Clock - Started_At);
begin
   if S.State = Ready and not Streaming then
      Started_At := Clock;
      Streaming := True;
      Win.Key_Changed (K.Space, 0, K.Press, (others => False));
      Ada.Text_IO.Put_Line ("frame,elapsed_s,submit_s,video_ns,audio_ns,device_bytes");
   elsif S.State in Failed | Empty | Stopped or S.Silent_Prompt or S.Error /= Videolib.Ok then
      Done := S.State /= Empty;
   elsif Streaming and S.State in Playing | Ended and S.Has_Frame and S.Position.Known
     and S.Position.Value /= Last_PTS
   then
      Last_PTS := S.Position.Value;
      Counted := Counted + 1;
      Peak := Guikit.Device_Memory.Amount'Max (Peak, Held);
      if Counted <= 25 then
         Warm := Peak;
      end if;
      if S.Audio_Position.Known then
         Paired := Paired + 1;
         Peak_Offset := Videolib.Tick'Max (Peak_Offset, abs (Last_PTS - S.Audio_Position.Value));
      end if;
      Ada.Text_IO.Put_Line (Counted'Image & "," & Elapsed'Image & "," & Cost'Image & "," &
        Last_PTS'Image & "," & (if S.Audio_Position.Known then S.Audio_Position.Value'Image else "") &
        "," & Held'Image);
   end if;
   if S.State = Ended then
      Ada.Text_IO.Put_Line ("frames" & Counted'Image & " paired" & Paired'Image &
        " offset ns" & Peak_Offset'Image & " warm bytes" & Warm'Image & " peak bytes" & Peak'Image);
      if Counted = Frames and then Paired + 1 >= Frames and then Peak_Offset <= 80_000_000
        and then Peak = Warm and then Warm > 0 and then abs (Elapsed - Duration (Frames) / 25) <= 1.0
        and then Last_PTS = Videolib.Tick (Frames - 1) * 40_000_000
      then
         Result := Pass;
      end if;
      Done := True;
   end if;
end Observe;
