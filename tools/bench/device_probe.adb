with Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Movies.Commands; use Movies.Commands;
with Movies.Playback; use Movies.Playback;
with Movies.Settings;
with Videolib;

--  Real device boundary. No preference store, default output change or external media search.
procedure Device_Probe is
   use type Videolib.Tick, Videolib.Status_Code;
   First : constant String := Ada.Command_Line.Argument (1);
   Second : constant String := Ada.Command_Line.Argument (2);
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, null, False);
   OK : Boolean;
   Generation : Identity := 0;
   Peak : Videolib.Tick := 0;
   Resume_At : Time;
   procedure Send (Kind : Action; Path : String := ""; Target : Videolib.Tick := 0) is
   begin
      Bus.Send ((Kind, Target, To_Unbounded_String (Path), False, Bus.Current.Status.Id, others => <>), OK);
      if not OK then
         raise Program_Error with Kind'Image;
      end if;
   end Send;
   procedure Sample (Name : String; Speed : Positive := 4; Error : Videolib.Status_Code := Videolib.Ok) is
      Start : Time;
   begin
      for I in 1 .. 1_000 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            if S.State in Failed | Ended or S.Silent_Prompt then
               raise Program_Error with Name & " " & S.State'Image & " " & S.Error'Image;
            end if;
            if S.State = Playing and S.Id.Generation = Generation and S.Error = Error and
              S.Speed = Speed and S.Audible and S.Audio_Position.Known and S.Position.Known and
              Movies.Settings.Output_Id (S.Prefs) = Name
            then
               if not Start.Known then
                  Start := S.Audio_Position;
                  if Resume_At.Known then
                     if abs (Start.Value - Resume_At.Value) > 80_000_000 then
                        raise Program_Error with "discontinuous resume";
                     end if;
                     Resume_At.Known := False;
                  end if;
               elsif S.Audio_Position.Value > Start.Value and S.Position.Value > 0 then
                  declare
                     Offset : constant Videolib.Tick := S.Audio_Position.Value - S.Position.Value;
                  begin
                     Peak := Videolib.Tick'Max (Peak, abs Offset);
                     Ada.Text_IO.Put_Line (Generation'Image & " " & Name & " speed " & Speed'Image &
                       "/4 offset ns" & Offset'Image & " " & S.Error'Image);
                  end;
                  return;
               end if;
            end if;
         end;
         delay 0.002;
      end loop;
      raise Program_Error with Name & " timeout " & Bus.Current.Status.Error'Image;
   end Sample;
begin
   if First = Second or not Movies.Settings.Valid_Output (First) or not Movies.Settings.Valid_Output (Second) then
      raise Constraint_Error with "supply two different output IDs";
   end if;
   Send (Open_Files, "obj/short.avi");
   Sample ("");
   Send (Select_Device, First);
   Generation := Generation + 1;
   Sample (First);
   Send (Select_Device, "movies.invalid-output-for-test");
   Sample (First, Error => Videolib.Io_Error);
   Send (Select_Device, Second);
   Generation := Generation + 1;
   Sample (Second);
   Send (Seek_To, Target => 400_000_000);
   Generation := Generation + 1;
   Sample (Second);
   Send (Set_Rate, Target => 5);
   Generation := Generation + 1;
   Sample (Second, 5);
   Send (Pause);
   Generation := Generation + 1;
   for I in 1 .. 500 loop
      exit when Bus.Current.Status.State = Paused;
      delay 0.002;
   end loop;
   declare
      Frozen : constant Snapshot := Bus.Current.Status;
   begin
      Resume_At := Frozen.Position;
      delay 0.100;
      if Frozen.State /= Paused or Frozen.Audible or Frozen.Id.Generation /= Generation
        or not Frozen.Position.Known or Bus.Current.Status.Audio_Position.Known
        or Bus.Current.Status.Position.Value /= Frozen.Position.Value
      then
         raise Program_Error with "pause failed";
      end if;
   end;
   Send (Play);
   Generation := Generation + 1;
   Sample (Second, 5);
   Send (Select_Device, First);
   Generation := Generation + 1;
   Sample (First, 5);
   Send (Stop);
   for I in 1 .. 500 loop
      exit when Bus.Current.Status.State = Stopped;
      delay 0.002;
   end loop;
   delay 0.150;
   declare
      S : constant Snapshot := Bus.Current.Status;
   begin
      if S.State /= Stopped or S.Audible or S.Has_Frame or S.Audio_Position.Known or S.Position.Known then
         raise Program_Error with "output retained after stop";
      end if;
   end;
   Send (Play);
   for I in 1 .. 3_000 loop
      exit when Bus.Current.Status.State in Ended | Failed;
      delay 0.002;
   end loop;
   declare
      S : constant Snapshot := Bus.Current.Status;
   begin
      Ada.Text_IO.Put_Line (S.State'Image & " video ns" & S.Position.Value'Image &
                            " audio ns" & S.Audio_Position.Value'Image);
      if S.State /= Ended or S.Audible or S.Error /= Videolib.Ok or not S.Audio_Position.Known
        or S.Position.Value /= 2_960_000_000 or abs (S.Audio_Position.Value - 3_000_000_000) > 1_000_000
      then
         raise Program_Error with "incomplete drain";
      end if;
   end;
   Send (Quit);
   if Peak > 80_000_000 then
      raise Program_Error with "offset ns" & Peak'Image;
   end if;
   Ada.Text_IO.Put_Line ("PASS");
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Bus.Send ((Kind => Quit, others => <>), OK);
      raise;
end Device_Probe;
