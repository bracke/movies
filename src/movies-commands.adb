with Movies.Timeline;
package body Movies.Commands is
   use Videolib;
   function Choose (List : Selection; Wanted : Settings.Language) return Natural is
      use type Settings.Language;
      Fallback : constant Natural := (if List.Preferred in 1 .. List.Count then List.Preferred
                                      else Natural'Min (1, List.Count));
   begin
      if Wanted /= Settings.Automatic and then Fallback > 0 and then List.Languages (Fallback) /= Wanted then
         for I in 1 .. List.Count loop
            if List.Languages (I) = Wanted then
               return I;
            end if;
         end loop;
      end if;
      return Fallback;
   end Choose;

   procedure Add_Chapter (S : in out Snapshot; Start : Time) is
      At_Index : Positive := 1;
   begin
      if not Start.Known or else Start.Value < 0 or else
        (S.Length.Known and then Start.Value >= S.Length.Value)
      then
         return;
      end if;
      while At_Index <= S.Chapter_Count and then S.Chapters (At_Index) < Start.Value loop
         At_Index := At_Index + 1;
      end loop;
      if At_Index > S.Chapters'Last or else
        (At_Index <= S.Chapter_Count and then S.Chapters (At_Index) = Start.Value)
      then
         return;
      end if;
      S.Chapter_Count := Natural'Min (S.Chapter_Count + 1, S.Chapters'Last);
      for I in reverse At_Index + 1 .. S.Chapter_Count loop
         S.Chapters (I) := S.Chapters (I - 1);
      end loop;
      S.Chapters (At_Index) := Start.Value;
   end Add_Chapter;

   function Adjacent_Chapter (S : Snapshot; Forward : Boolean) return Time is
   begin
      if S.Seekable and S.Position.Known then
         for I in 1 .. S.Chapter_Count loop
            declare
               Mark : constant Tick := S.Chapters ((if Forward then I else S.Chapter_Count - I + 1));
            begin
               if (if Forward then Mark > S.Position.Value else Mark < S.Position.Value) then
                  return (True, Mark);
               end if;
            end;
         end loop;
      end if;
      return (others => <>);
   end Adjacent_Chapter;

   function Enabled (S : Snapshot; C : Command) return Boolean is
      Running : constant Boolean := S.State in Playing | Paused;
      Active : constant Boolean := S.State in Ready | Playing | Paused | Ended | Stopped;
      Can_Play : constant Boolean := S.State in Ready | Paused | Stopped or else
        (S.State = Ended and S.Seekable);
      function Selectable (List : Selection) return Boolean is
        (if C.Target = 0 then List.Count > 1
         else C.Target in 1 .. Tick (List.Count) and then
           (C.Kind = Next_Subtitle or else C.Target /= Tick (List.Current)));
      Named : constant Boolean := Length (C.Path) in 1 .. 4_096;
   begin
      if S.State = Closing then
         return False;
      elsif C.Kind not in Quit | Open_Files | Queue_Add | Stop | Close_Media | Toggle_History | Clear_History
        | Apply_Settings
        and then (S.Id.Session /= C.Source.Session or else
                    (C.Kind in Save_Screenshot | Seek_To and then S.Id /= C.Source))
      then
         return False;
      end if;
      if C.Kind in New_Tab .. Close_Right and then (S.Exporting or S.State = Opening) then
         return False;
      end if;
      case C.Kind is
         when New_Tab => return S.Tabs.Count < Max_Tabs;
         when Select_Tab => return C.Target in 1 .. Tick (S.Tabs.Count) and C.Target /= Tick (S.Tabs.Active);
         when Close_Tab => return C.Target in 0 .. Tick (S.Tabs.Count) and (S.Tabs.Count > 1 or S.State /= Empty);
         when Reopen_Tab => return S.Tabs.Reopen and S.Tabs.Count < Max_Tabs;
         when Close_Others => return S.Tabs.Count > 1 and C.Target in 1 .. Tick (S.Tabs.Count);
         when Reorder_Tab => return C.Origin in 1 .. S.Tabs.Count and C.Target in 1 .. Tick (S.Tabs.Count);
         when Open_Tab => return Named and then
           (if C.Target = 0 then S.Tabs.Count < Max_Tabs else C.Target in 1 .. Tick (S.Tabs.Count));
         when Export_Tab | Finish_Move => return C.Target in 1 .. Tick (S.Tabs.Count) and Length (C.Path) > 0;
         when Restore_Session => return S.State = Empty and S.Tabs.Count = 1 and C.Target = 0;
         when Import_Tab => return S.Tabs.Count < Max_Tabs and Length (C.Path) > 0 and C.Target = 0;
         when Close_Right => return C.Target in 1 .. Tick (S.Tabs.Count - 1);
         when Quit | Toggle_History | Clear_History | Apply_Settings => return True;
         when Open_Recent => return S.Remember and C.Target in 0 .. 50;
         when Open_Files => return Named;
         when Queue_Add => return Named and S.Count < 1_000;
         when Close_Media => return S.State /= Empty;
         when Stop => return S.State in Opening | Ready | Playing | Seeking | Paused | Ended;
         when Play => return Can_Play;
         when Pause => return S.State = Playing;
         when Toggle_Play => return Can_Play or S.State = Playing;
         when Seek_To | Seek_By =>
            return S.State in Ready | Playing | Paused | Ended and then S.Seekable
              and then (if C.Kind = Seek_By then S.Position.Known else C.Target >= 0);
         when Select_Item => return S.Count > 0 and C.Target > 0 and C.Target /= Tick (S.Occurrence);
         when Previous_Item => return S.Index > 1;
         when Next_Item => return S.Index in 1 .. S.Count - 1;
         when Move_Up | Move_Down =>
            return S.Count > 1 and then
              (if C.Target > 0 then True
               elsif C.Target < 0 then False
               elsif C.Kind = Move_Up then S.Index > 1 else S.Index < S.Count);
         when Queue_Remove => return S.Count > 0 and C.Target >= 0;
         when Set_Repeat => return S.Count > 0;
         when Step_Forward | Step_Backward =>
            return S.State in Ready | Paused and S.Position.Known and S.Seekable;
         when Set_Volume => return Running and S.Has_Audio and C.Target in 0 .. 100;
         when Toggle_Mute => return Running and S.Has_Audio;
         when Adjust_Volume => return Running and S.Has_Audio and C.Target in -100 .. 100;
         when Adjust_Rate => return Running and S.Seekable and C.Target in -1 | 1;
         when Set_Rate => return Running and S.Seekable and C.Target in 1 .. 6 | 8 | 16;
         when Select_Device =>
            return Settings.Valid_Output (To_String (C.Path)) and then
              ((Running and S.Audible and S.Seekable) or else
                 (Length (C.Path) = 0 and then Settings.Output_Id (S.Prefs) /= "" and then not S.Audible));
         when Next_Audio => return Running and S.Seekable and Selectable (S.Audio);
         when Next_Video => return Running and S.Seekable and Selectable (S.Video);
         when Rotate => return Active and S.Has_Frame;
         when Next_Subtitle => return S.State in Playing | Paused | Ended and Selectable (S.Text_Tracks);
         when Subtitles => return S.State in Playing | Paused | Ended and (S.Has_Text or S.External_Captions);
         when Open_Subtitle => return Named and S.State in Playing | Paused | Ended;
         when Save_Screenshot => return Named and Active and S.Has_Frame;
      end case;
   end Enabled;

   function Gain_For (S : Snapshot; C : Command) return Gain_Change is
      Mute : constant Boolean := C.Kind = Toggle_Mute and not S.Muted;
      Gain : constant Natural :=
        (case C.Kind is
            when Set_Volume => Natural (C.Target),
            when Adjust_Volume => Integer'Max (0, Integer'Min (100, S.Volume + Integer (C.Target))),
            when others => S.Volume);
   begin
      return (Gain, (if Mute then 0 else Gain), Mute);
   end Gain_For;

   function Track_Index (List : Selection; Target : Videolib.Tick) return Positive is
     (if Target > 0 then Positive (Target) else List.Current mod List.Count + 1);

   function Destination (S : Snapshot; C : Command) return Tick is
      Last : constant Tick := (if S.Length.Known then Tick'Max (0, S.Length.Value) else Tick'Last);
      Base : constant Tick := (if C.Kind = Seek_To then 0 else Tick'Max (0, Tick'Min (Last, S.Position.Value)));
   begin
      return Tick (Timeline.Shift (Long_Long_Integer (Base), Long_Long_Integer (C.Target), Long_Long_Integer (Last)));
   end Destination;

   function At_Pixel (Length : Tick; X : Natural; Width : Positive) return Tick is
     (Tick (Timeline.Scale (Long_Long_Integer (Length), X, Width)));

   function Smoke return Boolean is
      S : Snapshot := (State => Playing, Position => (True, 0), Seekable => True, others => <>);
      Old : constant Command := (Kind => Seek_By, Target => 10, others => <>);
      Device : Tick := 0;
      Displayed : Tick := 0;
   begin
      for I in 1 .. 5 loop
         if S.State = Playing then
            Device := Device + 20;
         end if;
         S.Position.Value := Device;
         if S.Id = Old.Source then
            Displayed := Device;
         end if;
         if I = 3 and then Enabled (S, (Kind => Pause, others => <>)) then
            S.State := Paused;
         end if;
      end loop;
      if Displayed /= 60 or else Destination (S, Old) /= 70 then
         return False;
      end if;
      S.Id.Generation := 1;
      return Enabled (S, Old) and not Enabled (S, (Old with delta Kind => Seek_To)) and
        not Enabled (S, (Kind => Pause, Source => S.Id, others => <>));
   end Smoke;
end Movies.Commands;
