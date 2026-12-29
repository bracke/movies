separate (Movies.GUI.Session.Dispatch)
function Popup_Input return Boolean is
   P : Popup_State renames UI.Popup;
   A, B : Integer := 0;
   Over : Button := Scrubber;
   function Enabled_At (I : Positive) return Boolean is
     (Selectable (S, P, I));
   procedure Open (Kind : Surface) is
   begin
      P := (Kind => Kind, Anchor_X => Natural'Max (0, A), Anchor_Y => Natural'Max (0, B), others => <>);
      Populate (P, S);
      UI.Held := False;
      UI.Hover := Scrubber;
   end Open;
   procedure Move (From : Positive; Direction : Integer) is
      I : Positive := From;
   begin
      for Attempt in 1 .. P.Items.Last_Index loop
         if P.Kind = Palette or else Enabled_At (I) then
            P.Index := I;
            P.First := Layout (P, Width, Height).First;
            return;
         end if;
         I := 1 + (I - 1 + Direction) mod P.Items.Last_Index;
      end loop;
   end Move;
   procedure Open_Tabs is
      I : constant Natural := Tab_At (Strip_At (S, UI, Width), A);
      procedure Add (Kind : Action; Name, Hint : String) is
      begin
         P.Items.Append (Search.Item'
           (Id => Action'Pos (Kind), Label => To_Unbounded_String (Text (Name)),
            Shortcut => To_Unbounded_String (Hint),
            Enabled => (if Kind = Export_Tab then Can_Run (S, Settings.Detach_Tab)
                        else Enabled (S, (Kind => Kind, Source => S.Id, Target => P.Occurrence, others => <>))),
            others => <>));
      end Add;
   begin
      Open (Tab_Menu);
      P.Occurrence := Videolib.Tick (if I > 0 then I else S.Tabs.Active);
      Add (New_Tab, "tab.new", Settings.Binding (S.Prefs, Settings.Create_Tab));
      Add (Reopen_Tab, "tab.reopen", Settings.Binding (S.Prefs, Settings.Restore_Tab));
      Add (Close_Tab, "tab.close", Settings.Binding (S.Prefs, Settings.Close_File));
      Add (Close_Others, "tab.others", Settings.Binding (S.Prefs, Settings.Other_Tabs));
      Add (Close_Right, "tab.right", Settings.Binding (S.Prefs, Settings.Right_Tabs));
      Add (Export_Tab, "shortcut.detach_tab", Settings.Binding (S.Prefs, Settings.Detach_Tab));
      Move (1, 1);
   end Open_Tabs;
   procedure Open_Row (I : Positive) is
      procedure Add (Code : K.Key; Name, Hint : String; Active : Boolean) is
      begin
         P.Items.Append (Search.Item'
           (Id => K.Key'Pos (Code), Label => To_Unbounded_String (Name),
            Shortcut => To_Unbounded_String (Hint), Enabled => Active, others => <>));
      end Add;
   begin
      if UI.Panel = Information then
         declare
            R : Info_Row renames UI.Rows (I);
         begin
            UI.Cursor := I;
            Open (Inspector_Row);
            if R.Kind /= Quit then
               Add (K.Enter, Text (if R.Kind = Seek_To then "inspect.jump" else "inspect.select"), "Enter",
                    Enabled (S, (Kind => R.Kind, Target => R.Target, Source => S.Id, others => <>)));
            end if;
            Add (K.C, Text ("inspect.copy"), "Ctrl+C", True);
         end;
      else
         Open (Queue_Row);
         P.Occurrence := UI.Rows (I).Target;
         Add (K.Enter, Text ("queue.select"), "Enter", P.Occurrence /= Videolib.Tick (S.Occurrence));
         Add (K.Up, Settings.Caption (Settings.Earlier), "Ctrl+↑", I > 1);
         Add (K.Down, Settings.Caption (Settings.Later), "Ctrl+↓", I < UI.Rows.Last_Index);
         Add (K.Delete, Settings.Caption (Settings.Remove), "Delete", True);
         Add (K.F20, Settings.Caption (Settings.Open_New), "Ctrl+Enter", Can_Run (S, Settings.Open_New));
      end if;
      Move (1, 1);
      --  Keep the clicked row readable while the context menu is open.
      declare
         Y : constant Natural := 34 + (I - Top (UI, Height - Chrome)) * 28;
         H : constant Positive := Layout (P, Width, Height).H;
      begin
         P.Anchor_Y := (if Y + 28 + H <= Height - 6 then Y + 28
                        elsif Y >= H then Y - H else Y);
      end;
   end Open_Row;
   function Target return Surface is
     (case Over is
         when Softer | Louder | Mute_Button => Sound,
         when Caption => Subtitles_Menu,
         when Queue_Button | Previous | Following => Queue_Actions,
         when Capture_Button | Details | Full => Picture,
         when Scrubber => (if B >= Height - Footer - 8 then Transport
                           elsif B < 34 then File_Actions else Canvas),
         when others => (if Over in Tool then File_Actions else Transport));
begin
   if P.Kind = Closed and then Tab_Input (E) then
      return True;
   end if;
   if E.Wheel /= 0 then
      if P.Kind = Palette and then not P.Items.Is_Empty then
         Move (1 + (P.Index - 1 + E.Wheel) mod P.Items.Last_Index, 1);
      elsif P.Kind /= Closed and then not P.Items.Is_Empty then
         declare
            L : constant Popup_Layout := Layout (P, Width, Height);
         begin
            P.First := Integer'Max (1, Integer'Min (P.Items.Last_Index - (L.Last - L.First), L.First + E.Wheel));
            P.Index := Integer'Max (P.First, Integer'Min (P.First + L.Last - L.First, P.Index));
         end;
      elsif P.Kind = Closed and then (UI.Editing or not UI.Rows.Is_Empty or UI.Input /= None) then
         Key := (if E.Wheel < 0 then K.Up else K.Down);
         return False;
      end if;
      return True;
   end if;
   if UI.Dragging or UI.Input /= None or UI.Editing or
     (not UI.Rows.Is_Empty and UI.Panel not in Playlist | Information)
   then
      return E.Right_Click or E.Motion;
   end if;
   if E.Click or E.Motion then
      if Headless then
         A := Integer (E.X);
         B := Integer (E.Y);
      else
         Win.Get_Size (X, Y);
         if X = 0 or Y = 0 then
            return True;
         end if;
         A := Integer (E.X * Float (Width) / Float (X));
         B := Integer (E.Y * Float (Height) / Float (Y));
      end if;
      Over := Hit (A, B, Width, Height);
   end if;
   if E.Right_Click or Key = K.Menu or (Key = K.F10 and E.Shift) then
      if not UI.Rows.Is_Empty then
         if E.Right_Click then
            declare
               I : constant Integer := Top (UI, Height - Chrome) + (B - 34) / 28;
            begin
               if B in 34 .. 33 + (Height - Chrome) / 28 * 28 and I in 1 .. UI.Rows.Last_Index then
                  Open_Row (I);
               else
                  P.Kind := Closed;
               end if;
            end;
         else
            A := Width / 2;
            Open_Row (UI.Cursor);
         end if;
         return True;
      end if;
      if E.Right_Click and Show_Tabs (UI) and B in 34 .. 33 + Tab_Height then
         Open_Tabs;
         return True;
      end if;
      if not E.Right_Click then
         A := Width / 2;
         B := Height / 2;
         if UI.Keyboard then
            Over := UI.Focus;
            if Over in Tile then
               A := Left (Over, Width);
               B := Baseline (Over, Height);
            else
               B := Height - Footer;
            end if;
         end if;
      end if;
      Open (Target);
      return True;
   elsif P.Kind = Closed and not UI.Rows.Is_Empty then
      return E.Motion;
   elsif P.Kind not in Queue_Row | Inspector_Row | Tab_Menu and then
     ((Key = K.P and Mods in 1 | 3 | 8 | 10) or (Key = K.F1 and not E.Primary and P.Kind /= Palette)) then
      Open (Palette);
      return True;
   elsif P.Kind = Closed then
      if E.Motion or E.Click then
         UI.Hover := Over;
         if E.Click then
            UI.Held := E.Pressed;
         end if;
      end if;
      return E.Motion;
   end if;
   declare
      L : constant Popup_Layout := Layout (P, Width, Height);
      Count : constant Natural := P.Items.Last_Index;
   begin
      if E.Click or E.Motion then
         if A not in L.X .. L.X + L.W - 1 or B not in L.Y .. L.Y + L.H - 1 then
            if E.Click then
               P.Kind := Closed;
               UI.Suppress_Release := E.Pressed;
            end if;
            return True;
         end if;
         if P.Kind = Palette then
            declare
               Close : constant Guikit.Layout.Close_Button_Layout :=
                 Guikit.Layout.Panel_Close_Button (L.X, L.Y, L.W, L.H, Line_Size);
            begin
               if E.Click and then Close.Visible and then A in Close.X .. Close.X + Close.Width - 1
                 and then B in Close.Y .. Close.Y + Close.Height - 1
               then
                  P.Kind := Closed;
                  UI.Suppress_Release := E.Pressed;
                  return True;
               elsif A not in L.Rows_X .. L.Rows_X + L.Rows_Width - 1 then
                  return True;
               end if;
            end;
         end if;
         if B not in L.Y + L.Header .. L.Y + L.Header + (L.Last - L.First + 1) * L.Row_Size - 1 then
            return True;
         end if;
         if P.Kind = Palette and E.Motion then
            return True;
         end if;
         P.First := L.First;
         P.Index := L.First + (B - L.Y - L.Header) / L.Row_Size;
         if E.Motion or E.Pressed then
            return True;
         end if;
         Key := K.Enter;
      end if;
      if P.Kind = Inspector_Row and E.Primary and Key = K.C then
         P.Index := Count;
         Key := K.Enter;
      end if;
      if Key in K.Escape | K.F1 then
         P.Kind := Closed;
      elsif Key = K.F3 and P.Kind not in Queue_Row | Inspector_Row | Tab_Menu then
         P.Kind := Closed;
         return False;
      elsif P.Kind = Palette and (E.Code >= 32 or Key = K.Backspace or (Key = K.V and E.Primary)) then
         declare
            Field : Panel.Palette;
         begin
            Panel.Set_Query (Field, To_String (P.Query));
            if Key = K.Backspace then
               Panel.Backspace (Field, By_Word => E.Primary);
            elsif Key = K.V and E.Primary and not Headless then
               declare
                  Value : constant String := W.Clipboard.Get (Win);
               begin
                  if Value'Length <= 128 - Length (P.Query) and then Guikit.Utf8.Is_Valid (Value) then
                     Panel.Paste (Field, Value);
                  end if;
               end;
            elsif E.Code >= 32 and Length (P.Query) <= 124 then
               Panel.Insert (Field, Guikit.Utf8.Encode (E.Code));
            end if;
            P.Query := To_Unbounded_String (Panel.Query (Field));
         end;
         Populate (P, S);
      elsif Count > 0 then
         case Key is
            when K.Home => Move (1, 1);
            when K.Key_End => Move (Count, -1);
            when K.Up | K.Down | K.Tab | K.Page_Up | K.Page_Down =>
               declare
                  D : constant Integer := (if Key in K.Up | K.Page_Up or E.Shift then -1 else 1);
                  Step_Size : constant Positive := Integer'Max (1, L.Last - L.First + 1);
               begin
                  if P.Kind = Palette and Key in K.Page_Up | K.Page_Down then
                     Move (1 + (P.Index - 1 + D * Step_Size) mod Count, D);
                  elsif Key in K.Page_Up | K.Page_Down then
                     Move (Integer'Max (1, Integer'Min (Count, P.Index + D * Step_Size)), D);
                  else
                     Move (1 + (P.Index - 1 + D) mod Count, D);
                  end if;
               end;
            when K.Enter =>
               if Enabled_At (P.Index) then
                  if P.Kind = Tab_Menu then
                     if Action'Val (P.Items (P.Index).Id) = Export_Tab then
                        Detach (Positive (P.Occurrence));
                     else
                        Send (Action'Val (P.Items (P.Index).Id), Target => P.Occurrence);
                     end if;
                     P.Kind := Closed;
                     return True;
                  end if;
                  Key := K.Key'Val (P.Items (P.Index).Id);
                  if P.Kind = Inspector_Row then
                     P.Kind := Closed;
                     if Key = K.C then
                        if not Headless then
                           W.Clipboard.Set (Win, To_String (UI.Rows (UI.Cursor).Name));
                        end if;
                        return True;
                     end if;
                     declare
                        R : Info_Row renames UI.Rows (UI.Cursor);
                     begin
                        if R.Kind /= Quit and then
                          Enabled (S, (Kind => R.Kind, Target => R.Target, Source => S.Id, others => <>))
                        then
                           Send (R.Kind, Target => R.Target);
                        end if;
                     end;
                     if not UI.Busy then
                        UI.Rows.Clear;
                     end if;
                     return True;
                  elsif P.Kind = Queue_Row and Key = K.F20 then
                     P.Kind := Closed;
                     Open_Row_Tab (P.Occurrence);
                     return True;
                  elsif P.Kind = Queue_Row then
                     Send ((case Key is
                               when K.Enter => Select_Item, when K.Up => Move_Up,
                               when K.Down => Move_Down, when others => Queue_Remove),
                           Target => P.Occurrence);
                     P.Kind := Closed;
                     return True;
                  end if;
                  P.Kind := Closed;
                  if Key = K.F1 then
                     Open (Palette);
                  elsif Key = K.F12 then
                     Show_Formats (UI);
                  else
                     return False;
                  end if;
               end if;
            when others => null;
         end case;
      end if;
   end;
   return True;
end Popup_Input;
