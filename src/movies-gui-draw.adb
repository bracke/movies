separate (Movies.GUI)
function Draw (Model : View; UI : Controls; Width, Height : Positive;
               Font : in out Guikit.Text.Renderer) return GPU.Submission_Batch
is
   S : Snapshot renames Model.Status;
   F : Media.Picture renames Model.Frame;
   Prefs : Settings.Values renames S.Prefs;
   Zoom : constant Natural := Settings.Get (Prefs, Settings.Zoom);
   Boxes, Background : D.Rectangle_Command_Vectors.Vector;
   Labels : D.Text_Command_Vectors.Vector;
   Dynamic : D.Image_Quad := GPU.No_Dynamic_Image;
   Images : D.Image_Quad_Vectors.Vector;
   H : constant Positive := Height - Chrome;
   Showing : constant Boolean := UI.Popup.Kind /= Closed;
   Area_Menu : constant Popup_Layout := Layout (UI.Popup, Width, Height);
   Drawing_Menu : Boolean := False;
   procedure Put (X, Y, Span : Natural; Value : String; Color : D.Render_Color := D.Text_Color) is
      Visible : Natural := Span;
   begin
      if UI.Hidden then
         return;
      elsif Showing and then not Drawing_Menu and then
        Y < Area_Menu.Y + Area_Menu.H and then Y + 22 > Area_Menu.Y and then
        X < Area_Menu.X + Area_Menu.W and then X + Span > Area_Menu.X
      then
         if X + 6 >= Area_Menu.X then
            return;
         end if;
         Visible := Area_Menu.X - X - 6;
      end if;
      Labels.Append (D.Text_Command'(X, Y, Visible, 22, To_Unbounded_String (Value), Color, others => <>));
   end Put;
   procedure Box (X, Y, A, B : Natural; Color : D.Render_Color) is
   begin
      if UI.Hidden then
         return;
      end if;
      Boxes.Append (D.Rectangle_Command'(X, Y, A, B, Color));
   end Box;
   procedure Bars is separate;
   Strip : constant Natural := (if Show_Tabs (UI) then Tab_Height else 0);
   function Wrapped_Path (Path : String) return String is
      Capacity : constant Positive := (Width - 40) / Guikit.Layout.Caret_Advance_Width (22);
      First : Positive := Path'First;
      Result : Unbounded_String;
   begin
      while First <= Path'Last loop
         declare
            Row : constant String := Guikit.Utf8.Prefix_By_Units (Path (First .. Path'Last), Capacity);
         begin
            exit when Row = "";
            if First > Path'First then
               Append (Result, ASCII.LF);
            end if;
            Append (Result, Row);
            First := First + Row'Length;
         end;
      end loop;
      return To_String (Result);
   end Wrapped_Path;
   procedure Draw_Tabs is
      L : constant Strip_Layout := Strip_At (S, UI, Width);
      Size : constant Positive := L.Size;
      X : Natural := L.Left;
   begin
      Box (0, 34, Width, Tab_Height, D.Pane_Color);
      if L.Left > 0 then
         Put (8, 37, 20, (if Right_To_Left then "›" else "‹"),
              (if L.First > 1 then D.Text_Color else D.Disabled_Text_Color));
         Put (Width - 19, 37, 18, (if Right_To_Left then "‹" else "›"),
              (if L.Last < S.Tabs.Count then D.Text_Color else D.Disabled_Text_Color));
      end if;
      for I in L.First .. L.Last loop
         if I = S.Tabs.Active then
            Box (X, 34, Size - 1, Tab_Height, D.Selection_Color);
            Box (X, 34 + Tab_Height - 2, Size - 1, 2, D.Accent_Gold_Color);
         else
            Box (X + Size - 1, 38, 1, 20, D.Border_Color);
         end if;
         if UI.Drag_Tab /= 0 and UI.Hover_Tab = I then
            Box ((if UI.Drag_Tab < I then X + Size - 3 else X), 34, 3, Tab_Height, D.Accent_Gold_Color);
         end if;
         Put (X + 7, 37, Size - 33, Tab_Title (S, I));
         Put (X + Size - 20, 37, 19, "×", D.Muted_Text_Color);
         X := X + Size;
      end loop;
      if UI.Join_Tab in L.First .. L.Last + 1 then
         Box (L.Left + (UI.Join_Tab - L.First) * Size, 34, 3, Tab_Height, D.Accent_Gold_Color);
      end if;
      Put (X + 8, 37, 22, "+", D.Text_Color);
   end Draw_Tabs;
   procedure Setting (Y, Divide : Natural; Value : String) is
      use Settings;
      Key : constant Field := Field'Val (Row_Start (UI, H) + (Y - 34) / 28);
   begin
      if Is_Switch (Key) then
         Guikit.Widgets.Draw_Toggle (Boxes, Width, Height, Divide, Y + 4, 36, 19, Get (UI.Draft, Key) = 1);
         Put (Divide + 46, Y + 3, Width - Divide - 54, Value);
      elsif Width >= 400 then
         Guikit.Widgets.Draw_Number_Stepper
           (Boxes, Labels, Width, Height, Y + 1, 25, Y + 3, 22,
            Divide + 26, Width - Divide - 64, To_Unbounded_String (Value), Divide, Width - 36, 24,
            To_Unbounded_String ("−"), To_Unbounded_String ("+"));
      else
         Put (Divide, Y + 3, Width - Divide - 8, Value, D.Accent_Gold_Color);
      end if;
   end Setting;
   function Tooltip (B : Tile) return String is
      Name : constant String := Label (B, S);
      Chord : constant String := Hint (B, S);
      Limit : constant Positive := (Width - 36) / 11;
      Result : Unbounded_String;
      procedure Line (Value : String) is
         Start : Positive := Value'First;
         Units : Natural := 0;
      begin
         for I in Value'Range loop
            if Character'Pos (Value (I)) not in 128 .. 191 then
               if Units = Limit then
                  Append (Result, Value (Start .. I - 1) & ASCII.LF);
                  Start := I;
                  Units := 0;
               end if;
               Units := Units + 1;
            end if;
         end loop;
         Append (Result, Value (Start .. Value'Last));
      end Line;
   begin
      Line (Name);
      Append (Result, (if Name'Length + Chord'Length + 3 > Limit then "" & ASCII.LF else "   "));
      Line (Chord);
      if not Available (B, S) then
         Append (Result, ASCII.LF);
         Line (Text ("shortcut.disabled"));
      end if;
      return To_String (Result);
   end Tooltip;
   procedure Commands_Overlay is
      L : Popup_Layout renames Area_Menu;
      P : Popup_State renames UI.Popup;
   begin
      Drawing_Menu := True;
      Box (L.X + 3, L.Y + 4, L.W, L.H, D.Canvas_Color);
      Box (L.X, L.Y, L.W, L.H, D.Border_Color);
      Box (L.X + 1, L.Y + 1, L.W - 2, L.H - 2, D.Pane_Color);
      for Row of Nodes (S, UI, Width, Height) loop
         if Row.Y >= L.Y + L.Header then
            if Row.Y > L.Y + L.Header and then
              K.Key'Val (P.Items (L.First + (Row.Y - L.Y - L.Header) / 28).Id) in K.F1 | K.Q | K.U | K.I | K.F
            then
               Box (Row.X + 6, Row.Y - 1, Row.Width - 12, 1, D.Border_Color);
            end if;
            if Row.Focused then
               Box (Row.X, Row.Y, Row.Width, 27, D.Selection_Color);
            end if;
            declare
               Span : constant Positive := Integer'Min
                 (Row.Width - 90, Integer'Max (100, Length (Row.Description) * 10 + 10));
            begin
               Put (Row.X + 10, Row.Y + 3, Row.Width - Span - 13, To_String (Row.Name),
                    (if Row.Enabled then D.Text_Color else D.Disabled_Text_Color));
               Put (Row.X + Row.Width - Span, Row.Y + 3, Span - 4, To_String (Row.Description), D.Muted_Text_Color);
            end;
         end if;
      end loop;
      if L.Last - L.First + 1 < P.Items.Last_Index then
         Box (L.X + L.W - 4, L.Y + L.Header + (L.First - 1) * (L.H - L.Header - 6) / P.Items.Last_Index,
              2, (L.Last - L.First + 1) * (L.H - L.Header - 6) / P.Items.Last_Index, D.Accent_Gold_Color);
      end if;
   end Commands_Overlay;
begin
   Background.Append (D.Rectangle_Command'(0, 0, Width, Height, (case Settings.Get (Prefs, Settings.Backdrop) is
           when 1 => D.Pane_Color, when 2 => D.Toolbar_Color, when others => D.Canvas_Color)));
   Box (0, 0, Width, 34, D.Toolbar_Color);
   Box (0, H + 34, Width, Footer, D.Bottom_Bar_Color);
   if not UI.Rows.Is_Empty then
      Put (14, 6, Width - 24, Panel_Title (UI, Width));
   elsif UI.Editing then
      Put (14, 6, Width - 24, Text (if Width < 880 then "settings.button" else "pref.settings"));
   elsif UI.Dragging then
      Put (14, 6, Width - 24, Clock_Text (UI.Target) & "  > " & Clock_Text (UI.Preview.Actual));
   elsif Length (UI.Confirmation) > 0 then
      Put (14, 6, Width - 24, Text ("replace"));
   elsif UI.Input /= None and UI.Mark_Count > 0 then
      Put (14, 6, Width - 24, Text ("picker.confirm") & UI.Mark_Count'Image, D.Accent_Gold_Color);
   elsif UI.Input /= None then
      Put (14, 6, Width - 24, Text (case UI.Input is
              when File_Name => "open", when Additional => "add",
              when Device_Name => "device", when Subtitle_Name => "subtitle", when others => "save") &
              " > " & To_String (UI.Name) & "_");
   elsif not UI.Hidden then
      Bars;
      if Strip > 0 then
         Draw_Tabs;
      end if;
      if Width > 320 then
         Put (210, 6, Width - 300, (if S.Count = 0 then Text ("title")
              else S.Index'Image & " /" & S.Count'Image & "   " & To_String (S.Title)));
      end if;
   end if;
   if UI.Editing or not UI.Rows.Is_Empty then
      for Row of Nodes (S, UI, Width, Height, Behind => True) loop
         if Dialog (UI) and Row.Y = Height - 36 then
            Box (Row.X, Row.Y, Row.Width, Row.Height,
                 (if Row.X > Width / 2 then D.Selection_Color else D.Toolbar_Color));
            Put (Row.X + 6, Row.Y + 4, Row.Width - 12, To_String (Row.Name),
                 (if Row.Enabled then D.Text_Color else D.Disabled_Text_Color));
         else
            if Row.Focused then
               Box (6, Row.Y, Width - 12, 27, D.Selection_Color);
               Box (6, Row.Y, 3, 27, D.Accent_Gold_Color);
            elsif Dialog (UI) then
               Box (6, Row.Y, Width - 12, 27, D.Pane_Color);
            end if;
            declare
               Name : constant String := To_String (Row.Name);
               Split : constant Natural := Ada.Strings.Fixed.Index (Name, "   ");
               Divide : constant Natural := Width * 3 / 5;
            begin
               if Dialog (UI) and Split > 0 then
                  Put (18, Row.Y + 3, Divide - 24, Name (1 .. Split - 1));
                  if UI.Editing then
                     Setting (Row.Y, Divide, Name (Split + 3 .. Name'Last));
                  else
                     Put (Divide, Row.Y + 3, Width - Divide - 8, Name (Split + 3 .. Name'Last), D.Accent_Gold_Color);
                  end if;
               else
                  Put (18, Row.Y + 3, Width - 36, Name,
                       (if Row.Enabled or Row.Selected then D.Text_Color else D.Disabled_Text_Color));
               end if;
            end;
         end if;
      end loop;
   elsif Length (UI.Confirmation) > 0 then
      Put (12, 38, Width - 24, Ada.Directories.Simple_Name (To_String (UI.Output_Path)));
      Put (12, 70, Width - 24, To_String (UI.Output_Path));
      for Row of Nodes (S, UI, Width, Height, Behind => True) loop
         if Row.Y = 96 then
            Box (Row.X + 4, Row.Y, Row.Width - 8, Row.Height, D.Toolbar_Color);
            Put (Row.X + 10, Row.Y + 3, Row.Width - 20, To_String (Row.Name));
         end if;
      end loop;
   elsif UI.Input /= None then
      Put (12, 38, Width - 24, (if UI.Scanning or UI.Picker.Partial then "...  " else "") &
           (if UI.Input /= Device_Name then To_String (UI.Picker.Folder)
            else Device_Label (S, UI)));
      for I in First_Row (UI, H) .. UI.Picker.Rows.Last_Index loop
         declare
            Y : constant Natural := 66 + (I - First_Row (UI, H)) * 26;
         begin
            exit when Y + 26 > H + 34;
            if I = UI.Picker.Selected then
               Box (6, Y, Width - 12, 25, D.Selection_Color);
            end if;
            Put (12, Y, Width - 24, (if UI.Marked (I) then "[+] " else "") & UI.Picker.Rows.Element (I));
         end;
      end loop;
   elsif F.Width > 0 and F.Height > 0 then
      declare
         Area : constant Positive := (if Overlay_Controls (S, UI) then Height else H - Strip);
         Y : constant Natural := (if Overlay_Controls (S, UI) then 0 else 34 + Strip);
         Rect : constant Viewport.Rectangle := Viewport.Place
           (Positive'Max (1, Model.Clean.Width * 100 / UI.Scale),
            Positive'Max (1, Model.Clean.Height * 100 / UI.Scale), Width, Area, Zoom);
      begin
         Dynamic := (F.Pixels, F.Width, F.Height,
                     (Rect.X, Y + Rect.Y, Rect.Width, Rect.Height), (0, Y, Width, Area));
      end;
   else
      Put (24, 34 + (H + Strip) / 2 - 24, Width - 48, Text ("empty"));
      if H - Strip >= 56 then
         Put (24, 34 + (H + Strip) / 2 + 4, Width - 48, Text ("hint"), D.Muted_Text_Color);
      end if;
   end if;
   if UI.Dragging and then UI.Preview.Id = S.Id and then UI.Preview.Frame.Width > 0 then
      declare
         P : Media.Picture renames UI.Preview.Frame;
         X : constant Natural := (if Right_To_Left then Integer'Max (0, Width - P.Width - 8) else 8);
      begin
         Images.Append (D.Image_Quad'(P.Pixels, P.Width, P.Height,
                        (X, Integer'Max (34, Height - Footer - 8 - P.Height), P.Width, P.Height), (0, 34, Width, H)));
      end;
   end if;
   Box (0, Height - Footer, Width, 5,
        (if UI.Keyboard and UI.Focus = Scrubber then D.Text_Color else D.Border_Color));
   if S.Length.Known and then S.Length.Value > 0 and then S.Position.Known then
      Box (0, Height - Footer, Integer (Float (Width) * Float'Max
           (0.0, Float'Min (1.0, Float (S.Position.Value) / Float (S.Length.Value)))), 5, D.Accent_Gold_Color);
      for I in 1 .. S.Chapter_Count loop
         if S.Chapters (I) <= S.Length.Value then
            Box (Integer (Float (Width - 2) * (Float (S.Chapters (I)) / Float (S.Length.Value))),
                 Height - Footer - 2, 2, 9, D.Text_Color);
         end if;
      end loop;
   end if;
   Put (12, Height - Footer + 11, Width - 24, Status_Line (S, UI),
        (if UI.Busy or S.Error /= Videolib.Ok or S.Silent_Prompt or (S.Cue_Clipped and S.Captions)
         then D.Error_Text_Color else D.Text_Color));
   if UI.Popup.Kind = Palette then
      declare
         Frame : constant Palette_Frame := Build_Palette (S, UI.Popup, Width, Height);
      begin
         Boxes.Append (Frame.Boxes);
         Labels.Append (Frame.Labels);
      end;
   elsif Showing then
      Commands_Overlay;
   elsif UI.Tip and then Strip > 0 and then UI.Hover_Tab in 1 .. S.Tabs.Count
     and then UI.Press_Tab = 0 and then Length (S.Tabs.Names (UI.Hover_Tab)) > 0
   then
      Guikit.Widgets.Draw_Hover_Tooltip
        (Boxes, Labels, Width, Height, Width / 2, 60, Wrapped_Path (To_String (S.Tabs.Names (UI.Hover_Tab))), 22);
   elsif UI.Tip and UI.Hover in Tile and not UI.Hidden and UI.Rows.Is_Empty and not UI.Editing and UI.Input = None then
      Guikit.Widgets.Draw_Hover_Tooltip
        (Boxes, Labels, Width, Height, Left (UI.Hover, Width) + Cell (UI.Hover, Width) / 2,
         Baseline (UI.Hover, Height) + 18, Tooltip (UI.Hover), 22);
   end if;
   if Right_To_Left then
      Guikit.Mirroring.Mirror (Boxes, Width);
      Guikit.Mirroring.Mirror (Labels, Width);
   end if;
   return GPU.Build_Submission
     (Background, D.Triangle_Command_Vectors.Empty_Vector, D.Icon_Command_Vectors.Empty_Vector, Boxes,
      (Width => Width, Height => Height, Main_Width => Width, Main_Height => H, others => <>),
      D.Theme_Kind'Val (Settings.Get ((if UI.Editing then UI.Draft else Prefs), Settings.Theme)),
      Guikit.Text.Build_Glyphs (Font, D.Text_Command_Vectors.Empty_Vector, Labels), Images, Dynamic);
end Draw;
