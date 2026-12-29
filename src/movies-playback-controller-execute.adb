separate (Movies.Playback.Controller)
procedure Execute is
   Path : constant String := To_String (C.Path);
begin
   if C.Kind = Save_Screenshot then
      if Media.Regular (Path) then
         declare
            Version : constant History.Name := History.Revision (Path);
         begin
            for Slot of Slots loop
               if (for some Item of Slot.Queue => History.Revision (To_String (Item.Path)) = Version) then
                  Bus.Release_Frame (False);
                  S.Error := V.Io_Error;
                  return;
               end if;
            end loop;
         end;
      end if;
      Bus.Release_Frame (Enabled (S, C));
   end if;
   if not Enabled (S, C) then
      return;
   end if;
   S.Error := V.Ok;
   case C.Kind is
      when New_Tab .. Close_Right => Change_Tab;
      when Open_Files => Load (Path, 0, C.Start_Paused);
      when Toggle_History | Clear_History =>
         declare
            OK : Boolean;
         begin
            if C.Kind = Toggle_History then
               History.Set_Enabled (Store, not S.Remember, OK);
               Forget_Current := False;
            else
               History.Clear (Store, OK);
               Forget_Current := Forget_Current or OK;
            end if;
            S.Remember := History.Enabled (Store);
            if OK then
               Forget_Tabs (C.Kind = Clear_History);
               Resume_Point := (others => <>);
            end if;
            if OK and C.Kind = Toggle_History and S.Remember and S.Index > 0
              and S.State in Ready | Playing | Paused | Ended | Stopped
            then
               Remember (Accessed => True);
            else
               Recent_Files (Forget => OK and (C.Kind = Clear_History or not S.Remember));
            end if;
            if not OK then
               S.Error := V.Io_Error;
            end if;
         end;
      when Open_Recent =>
         declare
            N : constant Positive := Positive'Max (1, Natural (C.Target));
            Saved : constant String := History.Recent (Store, N);
         begin
            if C.Target > 0 and then (Path /= Saved or N > Settings.Get (S.Prefs, Settings.Recent_Limit)) then
               S.Error := V.Invalid_Argument;
            else
               Load (Saved, 0, C.Start_Paused);
            end if;
         end;
      when Queue_Add =>
         if S.Count = 0 then
            Load (Path, 0, C.Start_Paused);
         elsif Media.Regular (Path) then
            Append_Item (Path);
            S.Count := Items.Last_Index;
            Describe_Queue;
         else
            S.Error := V.Unreadable;
         end if;
      when Select_Item =>
         for I in 1 .. Items.Last_Index loop
            if V.Tick (Items (I).Id) = C.Target then
               Load (Name_At (I), I, C.Start_Paused);
               return;
            end if;
         end loop;
         S.Error := V.Invalid_Argument;
      when Previous_Item | Next_Item =>
         declare
            N : constant Positive := S.Index + (if C.Kind = Previous_Item then -1 else 1);
         begin
            Load (Name_At (N), N, C.Start_Paused);
         end;
      when Queue_Remove | Move_Up | Move_Down => Edit_Queue;
      when Set_Repeat =>
         S.Mode := (if S.Mode = Repeat_Queue then Once else Repeat_Mode'Succ (S.Mode));
      when Close_Media => Clear;
      when Toggle_Play | Play | Pause =>
         if S.State = Playing then
            Player.Apply (P.Hold, S.Error);
            if S.Error = V.Ok then
               New_Generation;
            end if;
         elsif S.State in Ready | Stopped then
            Start;
         else
            Silent_Approved := Silent_Approved or S.Silent_Prompt;
            S.Silent_Prompt := False;
            Player.Apply (P.Continue_Playing, S.Error);
            if S.Error = V.Ok then
               New_Generation;
            end if;
         end if;
      when Stop =>
         Player.Stop;
         Reset_Presentation;
         S.State := Stopped;
         S.Speed := Settings.Speeds (Settings.Get (S.Prefs, Settings.Default_Speed));
         Select_Defaults;
         S.Video.Current := Natural'Min (1, S.Video.Count);
         S.Silent_Prompt := False;
         S.Audible := False;
         S.Captions := False;
         S.Cue_Clipped := False;
         S.Cue := Null_Unbounded_String;
         New_Generation;
         S.Has_Frame := False;
         S.Position := (others => <>);
         S.Requested := (others => <>);
         Model.Frame := (others => <>);
         Model.Clean := (others => <>);
         Raw := (others => <>);
      when Step_Forward | Step_Backward | Seek_To | Seek_By =>
         declare
            Pending : View := Model;
         begin
            Pending.Status.State := Seeking;
            if C.Kind in Seek_To | Seek_By then
               Pending.Status.Requested := (True, Destination (S, C));
            end if;
            Bus.Publish (Pending);
         end;
         if S.State = Ready then
            Navigate_Still;
            return;
         end if;
         if C.Kind in Seek_To | Seek_By then
            S.Requested := (True, Destination (S, C));
            Player.Apply (P.Seek_Exact, S.Error, Position => S.Requested.Value);
         else
            Player.Apply ((if C.Kind = Step_Forward then P.Advance else P.Rewind_Frame), S.Error);
            S.Requested := (S.Error = V.Ok, Player.Position);
         end if;
         if S.Error = V.Ok then
            New_Generation;
            Refresh := True;
         end if;
      when Set_Volume | Adjust_Volume | Toggle_Mute =>
         declare
            Gain : constant Gain_Change := Gain_For (S, C);
         begin
            Player.Apply (P.Change_Gain, S.Error, Volume => Gain.Output);
            if S.Error = V.Ok then
               S.Muted := Gain.Muted;
               S.Volume := Gain.Volume;
               if Folder /= null then
                  declare
                     Prefs : History.Preferences := History.Options (Store);
                     Saved : Boolean;
                  begin
                     Prefs.Volume := Gain.Volume;
                     Prefs.Muted := Gain.Muted;
                     History.Configure (Store, Prefs, Saved);
                     if not Saved then
                        S.Error := V.Io_Error;
                     end if;
                  end;
               end if;
            end if;
         end;
      when Apply_Settings =>
         Save_Preferences;
      when Adjust_Rate | Set_Rate =>
         if C.Kind = Adjust_Rate then
            for I in Settings.Speeds'Range loop
               if Settings.Speeds (I) = S.Speed then
                  if I + Integer (C.Target) not in Settings.Speeds'Range then
                     return;
                  end if;
                  C.Target := V.Tick (Settings.Speeds (I + Integer (C.Target)));
                  exit;
               end if;
            end loop;
         end if;
         Player.Apply (P.Change_Rate, S.Error, Speed => Positive (C.Target));
         if S.Error = V.Ok then
            S.Speed := Positive (C.Target);
            New_Generation;
         end if;
      when Select_Device =>
         if S.Audible then
            Player.Apply (P.Choose_Device, S.Error, Device_Id => Path);
            if S.Error = V.Ok then
               New_Generation;
            end if;
         end if;
         if S.Error = V.Ok then
            Settings.Set_Output (S.Prefs, Path);
            if Folder /= null then
               declare
                  Saved : Boolean;
               begin
                  History.Configure (Store, (S.Volume, S.Muted, S.Prefs), Saved);
                  if not Saved then
                     S.Error := V.Io_Error;
                  end if;
               end;
            end if;
         end if;
      when Next_Audio => Cycle (S.Audio, P.Choose_Audio);
      when Next_Video => Cycle (S.Video, P.Choose_Video);
      when Rotate =>
         S.Turns := (S.Turns + 1) mod 4;
         if S.State = Ready then
            Model.Clean := Media.Share (Raw, S.Turns);
            Model.Frame := Model.Clean;
         else
            Refresh := True;
         end if;
      when Next_Subtitle =>
         declare
            N : constant Positive := Track_Index (S.Text_Tracks, C.Target);
         begin
            Player.Show_Subtitles (S.Text_Tracks.Tracks (N), S.Error);
            if S.Error = V.Ok then
               S.Text_Tracks.Current := N;
               Track := S.Text_Tracks.Tracks (N);
               S.External_Captions := False;
               External_Script := V.Subtitles.Scripts.Empty;
               S.Captions := True;
               Refresh := True;
            end if;
         end;
      when Subtitles =>
         if S.Captions then
            Player.Hide_Subtitles;
            S.Captions := False;
         elsif S.External_Captions then
            Player.Show_Subtitles (External_Script);
            S.Captions := True;
         else
            Player.Show_Subtitles (Track, S.Error);
            S.Captions := S.Error = V.Ok;
            if S.Captions then
               for I in 1 .. S.Text_Tracks.Count loop
                  if S.Text_Tracks.Tracks (I) = Track then
                     S.Text_Tracks.Current := I;
                     exit;
                  end if;
               end loop;
            end if;
         end if;
         Refresh := True;
      when Open_Subtitle => External_Text (Path);
      when Save_Screenshot | Quit => null;
   end case;
end Execute;
