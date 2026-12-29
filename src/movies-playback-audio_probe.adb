separate (Movies.Playback)
function Audio_Probe (Path : String) return Boolean is
   use Ada.Real_Time;
   Player : P.Player;
   Frame : V.Frames.Frame;
   Status : V.Status_Code;
   Heard : V.Timestamps.Timestamp;
   Deadline : constant Ada.Real_Time.Time := Clock + Seconds (10);
begin
   if not Media.Regular (Path) then
      return False;
   end if;
   Player.Play_File (Path, Status, Bounds => Media.Bounds);
   while Status = V.Ok and then Player.State = P.Playing and then Clock < Deadline loop
      Player.Current_Frame (Frame);
      Heard := Player.Audio_Position;
      if not Frame.Is_Null and then Heard.Known and then Heard.Value >= 80_000_000 then
         return True;
      end if;
      delay 0.005;
   end loop;
   return False;
end Audio_Probe;
