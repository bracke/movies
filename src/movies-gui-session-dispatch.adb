separate (Movies.GUI.Session)
procedure Dispatch (E : Event) is
   Key : K.Key := E.Key;
   Mods : constant Settings.Modifiers :=
     Boolean'Pos (E.Primary and not E.Super) + 2 * Boolean'Pos (E.Shift) + 4 * Boolean'Pos (E.Alt) +
     8 * Boolean'Pos (E.Super) + Boolean'Pos (E.Super and E.Control);
   Bound : Boolean := False;
   S : Snapshot renames Model.Status;
   X, Y : Glfw.Size;
   procedure Open_Row_Tab (Id : Videolib.Tick) is
   begin
      if not Can_Run (S, Settings.Open_New) then
         return;
      elsif UI.Panel = Recents then
         Send (Open_Tab, To_String (UI.Rows (UI.Cursor).Name));
      else
         for Item of Bus.Queue loop
            if Videolib.Tick (Item.Id) = Id then
               Send (Open_Tab, To_String (Item.Path));
               exit;
            end if;
         end loop;
      end if;
      UI.Rows.Clear;
   end Open_Row_Tab;
   function Popup_Input return Boolean is separate;
   procedure Full_Screen (Toggle : Boolean) is
   begin
      if Headless then
         UI.Fullscreen := Toggle and not UI.Fullscreen;
      elsif W.Full_Screen.Is_Full_Screen (Native) then
         W.Full_Screen.Leave (Native, Saved);
      elsif Toggle then
         W.Full_Screen.Enter (Native, Saved);
      end if;
   end Full_Screen;
   procedure Mark_Files (I : Natural; Range_Select, All_Files : Boolean := False) is
      First : constant Natural := (if All_Files then 1 elsif Range_Select and UI.Anchor > 0 then UI.Anchor else I);
      Last : constant Natural := (if All_Files then UI.Picker.Rows.Last_Index else I);
      Limit : constant Natural := 1_000 - (if UI.Input = Additional then S.Count else 0);
   begin
      UI.Name := Null_Unbounded_String;
      if I > 0 and not Range_Select then
         UI.Anchor := I;
      end if;
      for J in Natural'Min (First, Last) .. Natural'Max (First, Last) loop
         if J in 1 .. UI.Picker.Rows.Last_Index then
            declare
               Name : constant String := UI.Picker.Rows.Element (J);
            begin
               if Name'Length > 0 and then Name (Name'Last) /= '/' then
                  if UI.Marked (J) and not (All_Files or Range_Select) then
                     UI.Marked (J) := False;
                     UI.Mark_Count := UI.Mark_Count - 1;
                  elsif not UI.Marked (J) then
                     if UI.Mark_Count >= Limit then
                        UI.Busy := True;
                        return;
                     end if;
                     UI.Marked (J) := True;
                     UI.Mark_Count := UI.Mark_Count + 1;
                  end if;
               end if;
            end;
         end if;
      end loop;
   end Mark_Files;
   procedure Submit_Marked is
      Batch : Files.Vector;
   begin
      for I in 1 .. UI.Picker.Rows.Last_Index loop
         if UI.Marked (I) then
            declare
               Path : constant String := Chooser.Resolve (UI.Picker, UI.Picker.Rows.Element (I));
            begin
               if Path'Length not in 1 .. 4_096 then
                  UI.Busy := True;
                  return;
               end if;
               Batch.Append (Path);
            end;
         end if;
      end loop;
      if Next <= Pending.Last_Index or else Batch.Is_Empty
        or else (UI.Input = Additional and then S.Count + Batch.Last_Index > 1_000)
      then
         UI.Busy := True;
         return;
      end if;
      Batch_New := UI.Open_Separately;
      UI.Open_Separately := False;
      Append_Only := UI.Input = Additional;
      Pending.Move (Batch);
      Next := 1;
      UI.Input := None;
      UI.Mark_Count := 0;
      UI.Marked := [others => False];
   end Submit_Marked;
   procedure Picker_Input is separate;
   procedure Panel_Input is separate;
   function Step return Videolib.Tick is
     (if E.Shift and not Bound then 30_000_000_000 else
      Videolib.Tick (Settings.Get (S.Prefs, Settings.Seek_Seconds)) * 1_000_000_000);
begin
   if Saving then
      return;
   elsif not E.Motion then
      UI.Save_Error := Videolib.Ok;
      UI.Busy := False;
   end if;
   if Key = K.F11 and then not UI.Assigning and then Settings.Resolve (S.Prefs, Key, Mods) = K.F then
      Full_Screen (True);
      return;
   end if;
   if Length (UI.Confirmation) > 0 then
      if E.Click then
         if Headless then
            X := Glfw.Size (Width);
            Y := Glfw.Size (Height);
         else
            Win.Get_Size (X, Y);
         end if;
         declare
            Inside : constant Boolean := X > 0 and then Y > 0 and then E.X >= 0.0 and then E.X < Float (X)
              and then Integer (E.Y * Float (Height) / Float (Y)) in 96 .. 123;
         begin
            if E.Pressed then
               Replace_Pressed := Inside and not E.Right_Click and E.X >= Float (X) / 2.0 and Clock >= Confirm_After;
               return;
            elsif Inside and E.X < Float (X) / 2.0 then
               Key := K.Escape;
            elsif Inside and Replace_Pressed then
               Key := K.F4;
            end if;
            Replace_Pressed := False;
         end;
      end if;
      if Key = K.F4 and Mods = 0 then
         Send (Save_Screenshot, To_String (UI.Output_Path));
         UI.Input := None;
         Folders.Cancel;
         UI.Scanning := False;
      elsif Key /= K.Escape then
         return;
      end if;
      UI.Confirmation := Null_Unbounded_String;
      UI.Output_Path := Null_Unbounded_String;
      return;
   end if;
   if E.Click and then UI.Suppress_Release then
      UI.Suppress_Release := False;
      if not E.Pressed then
         return;
      end if;
   end if;
   if Key = K.F1 and E.Primary and UI.Input = None and not UI.Editing and not UI.Dragging
     and UI.Rows.Is_Empty
   then
      UI.Popup.Kind := Closed;
      Show_Formats (UI);
      return;
   end if;
   if Dialog (UI) and not UI.Assigning and not E.Click then
      if Key = K.S and Mods in 1 | 8 then
         Key := Dialog_Key (UI, 2);
      elsif Key = K.Tab and Mods in 1 | 3 | 8 | 10 then
         UI.Editing := not UI.Editing;
         if UI.Editing then
            UI.Rows.Clear;
         else
            UI.Cursor := 1;
            Shortcuts (UI, Remapping);
         end if;
         return;
      elsif Settings.Resolve (S.Prefs, Key, Mods) = K.F2 then
         UI.Rows.Clear;
         UI.Editing := False;
         return;
      elsif Settings.Resolve (S.Prefs, Key, Mods) = K.T then
         Settings.Change (UI.Draft, Settings.Theme, True);
         return;
      end if;
   end if;
   if Popup_Input then
      return;
   end if;
   if UI.Rows.Is_Empty and not UI.Editing and UI.Input = None and not UI.Dragging then
      if Key in K.Page_Up | K.Page_Down and Mods in 1 | 8 then
         Key := (if Key = K.Page_Up then K.F16 else K.F15);
      elsif Key = K.Tab and Mods not in 0 | 2 then
         Key := Settings.Resolve (S.Prefs, Key, Mods);
      end if;
   end if;
   if Dialog (UI) and E.Click and not E.Pressed then
      if Headless then
         X := Glfw.Size (Width);
         Y := Glfw.Size (Height);
      else
         Win.Get_Size (X, Y);
      end if;
      if X > 0 and then Y > 0 and then Integer (E.Y * Float (Height) / Float (Y)) in Height - 36 .. Height - 7 then
         if not UI.Assigning and then E.X >= 0.0 and then E.X < Float (X) then
            Key := Dialog_Key (UI, Natural (Float'Floor (3.0 * E.X / Float (X))));
         else
            return;
         end if;
      end if;
   end if;
   if UI.Dragging and then Key = K.Escape then
      End_Drag;
      return;
   end if;
   if UI.Rows.Is_Empty and then not UI.Editing and then UI.Input = None
     and then not E.Click and then Key = E.Key
     and then Settings.Allowed (Key)
   then
      declare
         Resolved : constant K.Key := Settings.Resolve (S.Prefs, Key, Mods);
      begin
         if Resolved /= K.Unknown then
            Key := Resolved;
            Bound := True;
         elsif Mods in 0 | 2 then
            Key := Settings.Resolve (S.Prefs, Key);
         elsif not (E.Primary and Key in K.P | K.S | K.Left | K.Right) then
            return;
         end if;
      end;
   end if;
   if not UI.Rows.Is_Empty or UI.Editing then
      Panel_Input;
      return;
   end if;
   if E.Click and Key = K.Unknown then
      UI.Keyboard := False;
      if Headless then
         X := Glfw.Size (Width);
         Y := Glfw.Size (Height);
      else
         Win.Get_Size (X, Y);
      end if;
      if X = 0 or Y = 0 then
         return;
      end if;
      declare
         A : constant Natural := Integer'Max (0, Integer'Min (Width - 1,
           Integer (E.X * Float (Width) / Float (X))));
         B : constant Integer := Integer (E.Y * Float (Height) / Float (Y));
      begin
         if UI.Input /= None then
            if not E.Pressed and B in 0 .. 33 and UI.Mark_Count > 0 then
               Submit_Marked;
               return;
            end if;
            if E.Pressed or B < 66 or B >= Height - Footer then
               return;
            end if;
            UI.Picker.Selected := First_Row (UI, Height - Chrome) + (B - 66) / 26;
            if UI.Picker.Selected > UI.Picker.Rows.Last_Index then
               UI.Picker.Selected := 0;
               return;
            end if;
            if UI.Input in File_Name | Additional and (E.Primary or E.Shift or UI.Mark_Count > 0) then
               Mark_Files (UI.Picker.Selected, E.Shift);
               return;
            end if;
            UI.Name := Null_Unbounded_String;
            Key := K.Enter;
         elsif UI.Dragging then
            if UI.Drag_Id = S.Id and then S.Length.Known and then S.Length.Value > 0 then
               Send (Seek_To, Target => At_Pixel (S.Length.Value, A, Width - 1));
            end if;
            End_Drag (Cancelled => False);
            return;
         elsif E.Pressed then
            if B in Height - Footer - 8 .. Height - Footer + 12 and then S.Length.Known and then S.Length.Value > 0
              and then Enabled (S, (Kind => Seek_To, Source => S.Id, others => <>))
            then
               UI.Dragging := True;
               UI.Drag_Id := S.Id;
               UI.Target := (others => <>);
            end if;
            return;
         elsif B in 0 .. 33 or B >= Height - 38 then
            declare
               Item : constant Button := Hit (A, B, Width, Height);
            begin
               if Item = Scrubber or else not Available (Item, S) then
                  return;
               end if;
               Key := Keys (Item);
            end;
         elsif B in Height - Footer - 8 .. Height - Footer + 12 and then S.Length.Known and then S.Length.Value > 0 then
            Send (Seek_To, Target => At_Pixel (S.Length.Value, A, Width - 1));
            return;
         elsif B < Height - Footer - 8 then
            Key := K.Space;
         else
            return;
         end if;
      end;
   end if;
   if UI.Input /= None then
      Picker_Input;
      return;
   end if;
   if Key = K.Tab then
      for I in Button loop
         if UI.Keyboard then
            UI.Focus := Button'Val ((Button'Pos (UI.Focus) + (if E.Shift then -1 else 1)) mod Button_Count);
         end if;
         UI.Keyboard := True;
         exit when Available (UI.Focus, S);
      end loop;
      return;
   elsif Key = K.Enter and UI.Keyboard then
      if not Available (UI.Focus, S) then
         return;
      end if;
      Key := Keys (UI.Focus);
   elsif not Bound and E.Primary and E.Shift and Key = K.S then
      Key := K.P;
   elsif not Bound and E.Primary and Key = K.S then
      Assist.Announce ((if Length (S.Cue) = 0 then Text ("cue.none") else To_String (S.Cue)));
      return;
   elsif not Bound and E.Primary and Key in K.Left | K.Right then
      declare
         Match : constant Commands.Time := Adjacent_Chapter (S, Key = K.Right);
      begin
         if Match.Known then
            Send (Seek_To, Target => Match.Value);
         end if;
         return;
      end;
   end if;
   case Key is
      when K.Q => Done := True;
      when K.F13 => Send (New_Tab);
      when K.F14 => Send (Reopen_Tab);
      when K.F15 | K.F16 =>
         declare
            Step : constant Integer := (if Key = K.F16 then -1 else 1);
         begin
            Send (Select_Tab, Target => Videolib.Tick (1 + (S.Tabs.Active - 1 + Step) mod S.Tabs.Count));
         end;
      when K.F17 | K.F18 =>
         Send ((if Key = K.F17 then Close_Others else Close_Right), Target => Videolib.Tick (S.Tabs.Active));
      when K.F19 => Detach (S.Tabs.Active);
      when K.O | K.P | K.L | K.A | K.F20 =>
         UI.Open_Separately := Key = K.F20;
         if Key = K.P then
            if not S.Has_Frame or S.Exporting then
               return;
            end if;
            Captured := Screenshot (Model);
            Captured_Id := S.Id;
         end if;
         UI.Input := (case Key is when K.O | K.F20 => File_Name, when K.P => PNG_Name,
                      when K.A => Additional, when others => Subtitle_Name);
         Browse;
         Ignore_Char := not E.Click and not E.Primary and E.Key /= K.Enter
           and E.Key in K.Space .. K.Grave_Accent;
         UI.Name := Null_Unbounded_String;
      when K.D =>
         if Enabled (S, (Kind => Select_Device, Source => S.Id, others => <>)) then
            UI.Input := Device_Name;
            UI.Name := Null_Unbounded_String;
            UI.Picker := (others => <>);
            if S.Audible then
               Folders.Request ("", Outputs => True);
               UI.Scanning := True;
            end if;
            Ignore_Char := not E.Click and E.Key in K.Space .. K.Grave_Accent;
         end if;
      when K.G => Send (Rotate);
      when K.K => Send (Next_Subtitle);
      when K.U => Send (Next_Audio);
      when K.Y => Send (Next_Video);
      when K.M => Send (Toggle_Mute);
      when K.Minus => Send (Adjust_Volume, Target => -5);
      when K.Equal => Send (Adjust_Volume, Target => 5);
      when K.Left_Bracket => Send (Adjust_Rate, Target => -1);
      when K.Right_Bracket => Send (Adjust_Rate, Target => 1);
      when K.Space => Send (Toggle_Play);
      when K.H => Send (Toggle_History);
      when K.J =>
         if S.Remember and not UI.Dragging then
            UI.Panel := Recents;
            UI.Cursor := 1;
            for Item of Bus.Recent loop
               UI.Rows.Append (Info_Row'(Item.Path, Open_Recent, Videolib.Tick (Item.Id)));
            end loop;
            if UI.Rows.Is_Empty then
               UI.Rows.Append (Info_Row'(To_Unbounded_String (Text ("no_recent")), Quit, 0));
            end if;
         end if;
      when K.C => Send (Clear_History);
      when K.Comma => Send (Step_Backward);
      when K.Period => Send (Step_Forward);
      when K.X => Send (Stop);
      when K.W => Send (if S.State = Opening then Close_Media else Close_Tab);
      when K.Home => Send (Seek_To);
      when K.Right => Send (Seek_By, Target => Step);
      when K.Left => Send (Seek_By, Target => -Step);
      when K.N => Send (Next_Item);
      when K.B => Send (Previous_Item);
      when K.Up => Send (Move_Up);
      when K.Down => Send (Move_Down);
      when K.Delete => Send (Queue_Remove);
      when K.R => Send (Set_Repeat);
      when K.S => Send (Subtitles);
      when K.I =>
         if S.Count > 0 then
            Inspect (S, UI);
         end if;
      when K.V =>
         if S.Count > 0 and not UI.Dragging then
            UI.Panel := Playlist;
            UI.Cursor := 1;
            for Item of Bus.Queue loop
               declare
                  Active : constant Boolean := Item.Id = S.Occurrence;
                  Number : constant Positive := UI.Rows.Last_Index + 1;
                  Name : constant String := Ada.Directories.Simple_Name (To_String (Item.Path));
               begin
                  if Active then
                     UI.Cursor := Number;
                  end if;
                  UI.Rows.Append (Info_Row'
                    (To_Unbounded_String ((if Active then "* " else "  ") & Number'Image & "  " & Name),
                     Select_Item, Videolib.Tick (Item.Id)));
               end;
            end loop;
         end if;
      when K.F3 =>
         if not UI.Dragging then
            UI.Cursor := 1;
            UI.Draft := S.Prefs;
            Settings.Set (UI.Draft, Settings.Record_History, Boolean'Pos (S.Remember));
            Shortcuts (UI, Remapping);
         end if;
      when K.F2 =>
         if not UI.Dragging then
            UI.Draft := S.Prefs;
            Settings.Set (UI.Draft, Settings.Record_History, Boolean'Pos (S.Remember));
            UI.Editing := True;
         end if;
      when K.Z | K.T =>
         UI.Draft := S.Prefs;
         Settings.Change (UI.Draft, (if Key = K.Z then Settings.Zoom else Settings.Theme), True);
         Send (Apply_Settings);
      when K.F | K.Escape => Full_Screen (Key = K.F);
      when others => null;
   end case;
end Dispatch;
