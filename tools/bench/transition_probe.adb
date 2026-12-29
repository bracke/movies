with Ada.Real_Time; use Ada.Real_Time;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO; use Ada.Text_IO;
with Movies.Commands; use Movies.Commands;
with Movies.Settings;
with Movies.Playback; use Movies.Playback;
with Videolib;
with Guikit.Shared_Bytes;

--  Exercise generation changes with a real device and the multitrack fixture.
procedure Transition_Probe is
   use type Videolib.Status_Code, Videolib.Tick, Guikit.Shared_Bytes.Bytes;
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, null, False);
   OK : Boolean;
   Draft : Movies.Settings.Values;
   Generation : Identity := 0;
   Cue : constant String := "Grüße שלום";
   Clip : constant String := "obj/multitrack.mkv";
   procedure Check (Condition : Boolean; Name : String) is
   begin
      if not Condition then
         raise Program_Error with Name;
      end if;
   end Check;

   procedure Send (Kind : Action; Value : Videolib.Tick := 0) is
      Start : constant Ada.Real_Time.Time := Clock;
      Feedback : Boolean := False;
   begin
      Bus.Send ((Kind, Value, To_Unbounded_String (Clip), False, Bus.Current.Status.Id, Draft, 0), OK);
      Check (OK, Kind'Image);
      if Kind not in Open_Files | Next_Subtitle | Set_Repeat then
         Generation := Generation + 1;
      end if;
      loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            Check (S.Error = Videolib.Ok and not S.Silent_Prompt, Kind'Image & " " & S.Error'Image);
            if Kind = Seek_To and then not Feedback and then
              (S.State = Seeking or else S.Id.Generation = Generation)
            then
               declare
                  Elapsed : constant Time_Span := Clock - Start;
               begin
                  Check (S.Requested.Known and then S.Requested.Value = Value, "seek target");
                  Put_Line ("seek feedback seconds" & To_Duration (Elapsed)'Image);
                  Check (Elapsed <= Milliseconds (100), "seek feedback");
                  Feedback := True;
               end;
            end if;
            exit when S.Id.Generation = Generation and S.Has_Frame and
              (case Kind is
                  when Open_Files => S.Audible and S.Position.Known,
                  when Next_Subtitle => To_String (S.Cue) = Cue,
                  when Set_Repeat => S.Mode = Repeat_Item,
                  when others => True);
         end;
         Check (Clock - Start < Seconds (5), "timeout " & Kind'Image);
         delay 0.002;
      end loop;
   end Send;

   procedure Sample (Speed, Track : Positive; Offset : Videolib.Tick := 0) is
      Last_Progress : Ada.Real_Time.Time := Clock;
      Peak, Last : Videolib.Tick := 0;
      Count : Natural := 0;
   begin
      while Count < 10 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            Check (S.State = Playing and S.Id.Generation = Generation and S.Speed = Speed
                   and S.Audio.Current = Track and S.Error = Videolib.Ok, S.State'Image & " " & S.Error'Image);
            if S.Audible and S.Audio_Position.Known and S.Position.Known and S.Position.Value > Last then
               Last := S.Position.Value;
               if S.Audio_Position.Value > 0 and Last >= Offset then
                  if Speed = 16 or Offset /= 0 then
                     Put_Line ("frame ns" & Last'Image & " audio ns" & S.Audio_Position.Value'Image);
                  end if;
                  Peak := Videolib.Tick'Max (Peak, abs (Last - S.Audio_Position.Value - Offset));
                  Count := Count + 1;
                  Last_Progress := Clock;
               end if;
            end if;
         end;
         --  Time out an actual stall, even when ten distinct frames take longer at 0.25x.
         if Clock - Last_Progress >= Seconds (3) then
            raise Program_Error with "clock stalled at speed" & Speed'Image & "/4 after" & Count'Image &
              " samples, frame ns" & Last'Image & " audio ns" & Bus.Current.Status.Audio_Position.Value'Image;
         end if;
         delay 0.002;
      end loop;
      Put_Line ("track" & Track'Image & " speed" & Speed'Image & "/4 peak ns" & Peak'Image);
      Check (Peak <= 80_000_000, "sync");
   end Sample;
   Rates : constant array (Positive range <>) of Positive := [1, 2, 3, 4, 5, 6, 8, 16];
   Signs : constant array (Positive range <>) of Integer := [1, -1, 0];
   Before : View;
begin
   Send (Open_Files);
   Sample (4, 1);
   Send (Next_Audio, 2);
   Sample (4, 2);
   Send (Pause);
   Send (Seek_To, 1_960_000_000);
   Send (Next_Subtitle, 2);
   Before := Bus.Current;
   Check (Before.Status.Position.Value = 1_960_000_000 and Before.Frame.Pixels /= Before.Clean.Pixels, "cue");
   Send (Step_Forward);
   declare
      After : constant View := Bus.Current;
   begin
      Check (After.Status.Position.Value = 2_000_000_000 and Length (After.Status.Cue) = 0 and
             After.Frame.Pixels = After.Clean.Pixels and After.Clean.Pixels /= Before.Clean.Pixels and
             not After.Status.Audio_Position.Known, "generation boundary");
   end;
   Send (Step_Backward);
   Check (To_String (Bus.Current.Status.Cue) = Cue, "cue restored");
   for Speed of Rates loop
      Send (Seek_To, 0);
      Send (Set_Rate, Videolib.Tick (Speed));
      Check (To_String (Bus.Current.Status.Cue) = Cue, "rate caption");
      Send (Play);
      Sample (Speed, 2);
      Send (Pause);
   end loop;
   Send (Set_Rate, 4);
   for Sign of Signs loop
      Send (Seek_To, 0);
      Movies.Settings.Set (Draft, Movies.Settings.Audio_Delay, Sign * 150);
      Movies.Settings.Set (Draft, Movies.Settings.Balance, Sign * 50);
      Movies.Settings.Set (Draft, Movies.Settings.Preserve_Pitch, Boolean'Pos (Sign = 0));
      Send (Apply_Settings);
      Send (Play);
      Sample (4, 2, Videolib.Tick (Sign) * 150_000_000);
      Send (Pause);
   end loop;
   Send (Seek_To, 3_920_000_000);
   Check (Length (Bus.Current.Status.Cue) = 0, "expired before repeat");
   Send (Set_Repeat);
   Send (Play);
   for I in 1 .. 1_000 loop
      exit when Bus.Current.Status.Id.Generation > Generation and then To_String (Bus.Current.Status.Cue) = Cue;
      delay 0.002;
   end loop;
   Check (To_String (Bus.Current.Status.Cue) = Cue, "repeat");
   Bus.Send ((Kind => Quit, others => <>), OK);
   Put_Line ("PASS");
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Bus.Send ((Kind => Quit, others => <>), OK);
      raise;
end Transition_Probe;
