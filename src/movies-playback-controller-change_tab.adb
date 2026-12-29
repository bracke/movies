separate (Movies.Playback.Controller)
procedure Change_Tab is
   Target : constant Positive := (if C.Target = 0 then Tabs.Active else Positive (C.Target));
   Next_Id : constant Stamp := (S.Id.Session + 1, 0);
   Prefs : constant Settings.Values := S.Prefs;
   Volume : constant Natural := S.Volume;
   Muted : constant Boolean := S.Muted;
   Switching : constant Boolean :=
     (case C.Kind is
         when Close_Tab => Target = Tabs.Active,
         when Close_Right => Target < Tabs.Active,
         when Close_Others => Target /= Tabs.Active,
         when others => True);

   procedure Park is
      Slot : Parked renames Slots (Tabs.Active);
   begin
      Remember;
      Player.Stop;
      Slot.Status := S;
      Slot.Status.Tabs := (others => <>);
      Slot.Queue.Move (Items);
      Slot.Version := Signature;
      Slot.Resume := Resume_Point;
      Slot.Navigation := Navigation_Point;
      Slot.Script := External_Script;
      Slot.Text := Track;
      Slot.Forget := Forget_Current;
      Slot.Returning := Restored or S.State in Playing | Paused | Seeking;
      if Slot.Returning and S.Seekable then
         Slot.Navigation := (if S.State = Seeking then S.Requested else S.Position);
      end if;
      Reset_Presentation;
      Model := (others => <>);
      Raw := (others => <>);
      Serial := 0;
   end Park;

   procedure Remove (I : Positive) is
   begin
      Closed_Tab := Slots (I);
      Tabs.Reopen := True;
      for J in I .. Tabs.Count - 1 loop
         Slots (J) := Slots (J + 1);
         Tabs.Names (J) := Tabs.Names (J + 1);
      end loop;
      Slots (Tabs.Count) := (others => <>);
      Tabs.Names (Tabs.Count) := Null_Unbounded_String;
      Tabs.Count := Positive'Max (1, Tabs.Count - 1);
      Tabs.Active := (if I < Tabs.Active then Tabs.Active - 1 else Positive'Min (Tabs.Active, Tabs.Count));
   end Remove;

   procedure Activate is
      Slot : Parked renames Slots (Tabs.Active);
      Report : V.Thumbnails.Thumbnail_Report;
   begin
      S := Slot.Status;
      Items.Move (Slot.Queue);
      Signature := Slot.Version;
      Resume_Point := Slot.Resume;
      Navigation_Point := Slot.Navigation;
      External_Script := Slot.Script;
      Track := Slot.Text;
      Forget_Current := Slot.Forget;
      Restored := Slot.Returning;
      Slot := (others => <>);
      S.Id := Next_Id;
      S.Prefs := Prefs;
      S.Volume := Volume;
      S.Muted := Muted;
      S.Remember := History.Enabled (Store);
      S.Audible := False;
      S.Silent_Prompt := False;
      S.Audio_Position := (others => <>);
      S.Has_Frame := False;
      S.Cue := Null_Unbounded_String;
      S.Cue_Clipped := False;
      if S.Index = 0 then
         return;
      end if;
      Model.Source := Items (S.Index).Path;
      Model.Revision := Signature;
      if S.State = Stopped then
         return;
      end if;
      declare
         Path : constant String := To_String (Model.Source);
         Seek : constant Boolean := S.Seekable and Navigation_Point.Known;
      begin
         if not Media.Regular (Path) or else History.Revision (Path) /= Signature then
            S.Error := V.Unreadable;
         else
            V.Thumbnails.Extract_File
              (Path, (Policy => (if Seek then V.Thumbnails.At_Time else V.Thumbnails.First_Frame),
                      Time => Navigation_Point.Value, Render => Media.Options, others => <>),
               Raw, Report, S.Error, Media.Budget (Prefs), Bus.Cancellation,
               (if S.Video.Current > 0 then S.Video.Tracks (S.Video.Current) else V.No_Track));
            if History.Revision (Path) /= Signature then
               S.Error := V.Unreadable;
            end if;
         end if;
      end;
      if S.Error /= V.Ok then
         S.State := Failed;
         return;
      end if;
      S.State := Ready;
      S.Position := Report.Actual;
      S.Requested := S.Position;
      Model.Frame := Media.Share (Raw, S.Turns);
      Model.Clean := Model.Frame;
      S.Has_Frame := True;
   end Activate;
begin
   if Switching then
      Park;
   end if;
   case C.Kind is
      when New_Tab | Reopen_Tab =>
         Tabs.Count := Tabs.Count + 1;
         Tabs.Active := Tabs.Count;
         if C.Kind = Reopen_Tab then
            Slots (Tabs.Active) := Closed_Tab;
            Closed_Tab := (others => <>);
            Tabs.Reopen := False;
         end if;
      when Select_Tab => Tabs.Active := Target;
      when Close_Tab => Remove (Target);
      when Close_Right | Close_Others =>
         for I in reverse 1 .. Tabs.Count loop
            if I > Target or (I < Target and C.Kind = Close_Others) then
               Remove (I);
            end if;
         end loop;
         if Switching then
            Tabs.Active := Tabs.Count;
         end if;
      when others => null;
   end case;
   if Switching then
      Activate;
   end if;
   Describe_Queue;
end Change_Tab;
