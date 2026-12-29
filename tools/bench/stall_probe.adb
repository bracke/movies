with Ada.Real_Time; use Ada.Real_Time;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Movies.Commands; use Movies.Commands;
with Movies.Playback; use Movies.Playback;
with Videolib;

--  Run only against an isolated test output server. The harness suspends
--  that server on the first clock sample, then resumes it after failure.
procedure Stall_Probe is
   use type Videolib.Status_Code, Videolib.Tick;
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, null, False);
   Started : constant Ada.Real_Time.Time := Clock;
   Ready_Sent, OK : Boolean := False;
begin
   Bus.Send ((Kind => Open_Files, Path => Ada.Strings.Unbounded.To_Unbounded_String ("obj/short.avi"),
              others => <>), OK);
   while OK and then Clock - Started < Seconds (8) loop
      declare
         S : constant Snapshot := Bus.Current.Status;
      begin
         if S.State = Failed and Ready_Sent and S.Error = Videolib.Timed_Out and not S.Audible then
            Ada.Text_IO.Put_Line ("PASS " & S.Error'Image & " after" & To_Duration (Clock - Started)'Image);
            Ada.Text_IO.Flush;
            Bus.Send ((Kind => Quit, others => <>), OK);
            return;
         end if;
         exit when S.State in Failed | Ended;
         if S.Audible and S.Audio_Position.Known and S.Audio_Position.Value > 0 and not Ready_Sent then
            Ready_Sent := True;
            Ada.Text_IO.Put_Line ("READY");
            Ada.Text_IO.Flush;
         end if;
      end;
      delay 0.005;
   end loop;
   raise Program_Error with Bus.Current.Status.State'Image & " " & Bus.Current.Status.Error'Image;
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Bus.Send ((Kind => Quit, others => <>), OK);
      raise;
end Stall_Probe;
