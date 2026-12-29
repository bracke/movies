separate (Movies.Playback.Controller)
procedure Save_Preferences is
   Saved : Boolean := True;
   Cleared : Boolean := False;
   Draft : Settings.Values := C.Prefs;
   Was_Enabled : constant Boolean := S.Remember;
   Clear_Saved : constant Boolean :=
     C.Target = Save_Dialog and Settings.Get (Draft, Settings.Clear_On_Save) = 1;
   Recording : constant History.Consent :=
     (if C.Target /= Save_Dialog then History.Preserve
      elsif Settings.Get (Draft, Settings.Record_History) = 1 then History.Enable else History.Disable);
begin
   if S.State in Playing | Paused and then not P."=" (Tuning (Draft), Tuning (S.Prefs)) then
      if S.Seekable then
         Player.Apply (P.Tune_Sound, S.Error, Tuning => Tuning (Draft));
      else
         S.Error := V.Not_Seekable;
      end if;
      if S.Error = V.Ok then
         New_Generation;
      else
         --  Reject just the audio change. Privacy requests still have to reach storage.
         for Key in Settings.Balance .. Settings.Preserve_Pitch loop
            Settings.Set (Draft, Key, Settings.Get (S.Prefs, Key));
         end loop;
      end if;
   end if;
   Settings.Resize (Draft, Settings.Geometry (S.Prefs));
   Settings.Set_Output (Draft, Settings.Output_Id (S.Prefs));
   if Folder /= null then
      Settings.Set (Draft, Settings.Record_History, 0);
      Settings.Set (Draft, Settings.Clear_On_Save, 0);
      History.Configure (Store, (S.Volume, S.Muted, Draft), Saved, Recording);
      S.Remember := History.Enabled (Store);
      if Clear_Saved then
         History.Clear (Store, Cleared);
         Forget_Current := Forget_Current or Cleared;
         Saved := Saved and Cleared;
      end if;
   end if;
   if Settings.Get (Draft, Settings.Default_Repeat) /=
     Settings.Get (S.Prefs, Settings.Default_Repeat)
   then
      S.Mode := Repeat_Mode'Val (Settings.Get (Draft, Settings.Default_Repeat));
   end if;
   S.Prefs := Draft;
   if Cleared or (Was_Enabled and not S.Remember) then
      Forget_Tabs (Cleared);
   end if;
   if not S.Remember or Forget_Current or Settings.Get (Draft, Settings.Resume_Enabled) = 0 then
      Resume_Point := (others => <>);
   end if;
   if S.Remember and not Was_Enabled and not Clear_Saved and S.Index > 0
     and S.State in Ready | Playing | Paused | Ended | Stopped
   then
      Forget_Current := False;
      Remember (Accessed => True);
   else
      Recent_Files (Forget => (Was_Enabled and not S.Remember) or Cleared);
   end if;
   Refresh := S.Captions;
   if not Saved then
      S.Error := V.Io_Error;
   end if;
end Save_Preferences;
