separate (Movies.Playback.Controller)
procedure Change_Tab is
   Target : constant Positive := (if C.Target = 0 then Tabs.Active else Positive (C.Target));
   Next_Id : constant Stamp := (S.Id.Session + 1, 0);
   Prefs : constant Settings.Values := S.Prefs;
   Volume : constant Natural := S.Volume;
   Muted : constant Boolean := S.Muted;
   Switching : constant Boolean :=
     (case C.Kind is
         when Close_Tab | Finish_Move => Target = Tabs.Active,
         when Reorder_Tab | Export_Tab => False,
         when Open_Tab => C.Target = 0 or Target /= Tabs.Active,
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
      Slot.Caption_Path := External_Path;
      Slot.Caption_Version := External_Version;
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
      if C.Kind /= Finish_Move then
         if Closed_Tabs.Last_Index = 25 then
            Closed_Tabs.Delete_First;
         end if;
         Slots (I).Place := I;
         Closed_Tabs.Append (Slots.Element (I));
         Tabs.Reopen := True;
      end if;
      Slots.Delete (I);
      Tabs.Names.Delete (I);
      if Slots.Is_Empty then
         Slots.Append (Parked'(others => <>));
         Tabs.Names.Append (Null_Unbounded_String);
      end if;
      Tabs.Count := Positive'Max (1, Tabs.Count - 1);
      Tabs.Active := (if I < Tabs.Active then Tabs.Active - 1 else Positive'Min (Tabs.Active, Tabs.Count));
   end Remove;

   procedure Insert_Tab (Item : Parked; Place : Natural := 0) is
      At_Index : constant Positive := (if Place in 1 .. Tabs.Count then Place else Tabs.Count + 1);
   begin
      Slots.Insert (At_Index, Item);
      Tabs.Names.Insert (At_Index, Null_Unbounded_String);
      Tabs.Count := Slots.Last_Index;
      Tabs.Active := At_Index;
   end Insert_Tab;

   procedure Prepare_Restored (Slot : in out Parked) is
      Old : Snapshot renames Slot.Status;
      Info : Snapshot;
      First : Imagelib.Image;
      Video : V.Track_Id;
      Path : constant String := To_String (Slot.Queue (Old.Index).Path);
   begin
      if not Media.Regular (Path) or else History.Revision (Path) /= Slot.Version then
         Old.Error := V.Unreadable;
         return;
      end if;
      Media.Prepare (Path, Info, Video, First, Bus.Cancellation, Media.Budget (Prefs));
      if Info.Error /= V.Ok or Old.Video.Current > Info.Video.Count or Old.Audio.Current > Info.Audio.Count
        or Old.Text_Tracks.Current > Info.Text_Tracks.Count
      then
         Old.Error := V.Unreadable;
         return;
      end if;
      Info.Index := Old.Index;
      Info.Count := Old.Count;
      Info.Mode := Old.Mode;
      Info.Speed := Old.Speed;
      Info.Turns := Old.Turns;
      if Old.Video.Current > 0 then
         Info.Video.Current := Old.Video.Current;
      end if;
      if Old.Audio.Current > 0 then
         Info.Audio.Current := Old.Audio.Current;
      end if;
      if Old.Text_Tracks.Current > 0 then
         Info.Text_Tracks.Current := Old.Text_Tracks.Current;
         Slot.Text := Info.Text_Tracks.Tracks (Info.Text_Tracks.Current);
         Info.Captions := Old.Captions;
      end if;
      if Old.External_Captions then
         Info.External_Captions := True;
         Info.Captions := Old.Captions;
      end if;
      Old := Info;
      Slot.Unloaded := False;
   end Prepare_Restored;

   procedure Activate is
      Slot : Parked renames Slots (Tabs.Active);
      Report : V.Thumbnails.Thumbnail_Report;
      Read_Text : constant Boolean := Slot.Unloaded and Slot.Status.External_Captions;
   begin
      if Slot.Unloaded then
         Prepare_Restored (Slot);
      end if;
      S := Slot.Status;
      Items.Move (Slot.Queue);
      Signature := Slot.Version;
      Resume_Point := Slot.Resume;
      Navigation_Point := Slot.Navigation;
      External_Script := Slot.Script;
      External_Path := Slot.Caption_Path;
      External_Version := Slot.Caption_Version;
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
      if S.Error /= V.Ok then
         S.State := Failed;
         return;
      elsif S.State = Stopped then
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
      if Read_Text then
         S.External_Captions := False;
         External_Text (To_String (External_Path), Attach => False);
         if not S.External_Captions then
            S.Captions := False;
         end if;
      end if;
   end Activate;
   Valid : Boolean;
   Token_End : Natural := 0;
begin
   if C.Kind = Export_Tab then
      Save_Tabs (Model.Parcel, Target);
      if Length (Model.Parcel) = 0 then
         S.Error := V.Io_Error;
      else
         Model.Parcel := C.Path & ASCII.LF & Model.Parcel;
      end if;
      return;
   elsif C.Kind = Finish_Move then
      if Index (Model.Parcel, To_String (C.Path) & ASCII.LF) /= 1 then
         return;
      end if;
      Model.Parcel := Null_Unbounded_String;
   elsif C.Kind = Import_Tab then
      Token_End := Index (C.Path, "" & ASCII.LF);
      if Token_End not in 2 .. 80 then
         return;
      end if;
      Parse_Tabs (Unbounded_Slice (C.Path, Token_End + 1, Length (C.Path)), True, Valid);
      if not Valid then
         S.Error := V.Unreadable;
         return;
      end if;
   elsif C.Kind = Restore_Session then
      if Folder = null or else Settings.Get (Prefs, Settings.Restore_Tabs) = 0 then
         return;
      elsif C.Origin in History.Window_Index and then History.Joined (Store) then
         Parse_Tabs (History.Read_Window (Folder.all, C.Origin), False, Valid);
      elsif S.Remember and C.Origin = 0 then
         Parse_Tabs (History.Fetch (Folder.all, History.Workspace), False, Valid);
      else
         return;
      end if;
      if not Valid then
         return;
      end if;
      Activate;
      Describe_Queue;
      return;
   end if;
   if Switching then
      Park;
   end if;
   case C.Kind is
      when Reorder_Tab =>
         declare
            Moved : constant Parked := Slots (C.Origin);
            Path : constant History.Name := Tabs.Names (C.Origin);
         begin
            if Target < C.Origin then
               for I in reverse Target .. C.Origin - 1 loop
                  Slots (I + 1) := Slots (I);
                  Tabs.Names (I + 1) := Tabs.Names (I);
               end loop;
               if Tabs.Active in Target .. C.Origin - 1 then
                  Tabs.Active := Tabs.Active + 1;
               end if;
            elsif Target > C.Origin then
               for I in C.Origin .. Target - 1 loop
                  Slots (I) := Slots (I + 1);
                  Tabs.Names (I) := Tabs.Names (I + 1);
               end loop;
               if Tabs.Active in C.Origin + 1 .. Target then
                  Tabs.Active := Tabs.Active - 1;
               end if;
            end if;
            if S.Tabs.Active = C.Origin then
               Tabs.Active := Target;
            end if;
            Slots (Target) := Moved;
            Tabs.Names (Target) := Path;
         end;
      when Open_Tab =>
         if C.Target = 0 then
            Insert_Tab ((others => <>));
         else
            Tabs.Active := Target;
         end if;
      when Import_Tab =>
         declare
            Item : constant Parked := Slots.Last_Element;
         begin
            Slots.Delete_Last;
            if Tabs.Count = 1 and S.State = Empty and Slots (1).Status.State = Empty then
               Slots.Replace_Element (1, Item);
            else
               Insert_Tab (Item, C.Origin);
            end if;
         end;
      when New_Tab => Insert_Tab ((others => <>));
      when Reopen_Tab =>
         Insert_Tab (Closed_Tabs.Last_Element, Closed_Tabs.Last_Element.Place);
         Closed_Tabs.Delete_Last;
         Tabs.Reopen := not Closed_Tabs.Is_Empty;
      when Select_Tab => Tabs.Active := Target;
      when Close_Tab | Finish_Move => Remove (Target);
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
   if C.Kind = Import_Tab and S.Error = V.Ok then
      Model.Receipt := Unbounded_Slice (C.Path, 1, Token_End - 1);
   elsif C.Kind = Open_Tab then
      Load (To_String (C.Path), 0, C.Start_Paused);
   end if;
end Change_Tab;
