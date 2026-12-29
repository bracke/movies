separate (Movies.GUI)
function Nodes (S : Snapshot; UI : Controls; Width, Height : Positive; Behind : Boolean := False)
                return D.Accessibility_Node_Vectors.Vector
is
   List : D.Accessibility_Node_Vectors.Vector;
   procedure Footer_Actions is
   begin
      if Dialog (UI) then
         for I in 0 .. 2 loop
            List.Append (D.Accessibility_Node'
              (Role => D.Role_Button, Name => To_Unbounded_String
                 (Text (case I is when 0 => "dialog.reset", when 1 => "dialog.cancel", when others => "dialog.save")),
               X => I * Width / 3 + 4, Y => Height - 36, Width => Width / 3 - 8, Height => 30,
               Enabled => not UI.Assigning, others => <>));
         end loop;
      end if;
   end Footer_Actions;
begin
   if UI.Popup.Kind /= Closed and not Behind then
      declare
         P : Popup_State renames UI.Popup;
         L : constant Popup_Layout := Layout (P, Width, Height);
      begin
         if P.Kind = Palette then
            List.Append (D.Accessibility_Node'
              (Role => D.Role_Text_Input, Name => Text ("commands") & " " & P.Query, X => L.X, Y => L.Y,
               Width => L.W, Height => L.Header, Focused => P.Items.Is_Empty,
               Description => To_Unbounded_String (if P.Items.Is_Empty then Text ("palette.empty") else ""),
               others => <>));
         end if;
         for I in L.First .. L.Last loop
            declare
               Item : Search.Item renames P.Items (I);
            begin
               List.Append (D.Accessibility_Node'
                 (Role => D.Role_Menu_Item, Name => Item.Label, Description => Item.Shortcut,
                  X => L.X + 4, Y => L.Y + L.Header + (I - L.First) * 28, Width => L.W - 8, Height => 28,
                  Enabled => Selectable (S, P, I), Focused => I = P.Index, others => <>));
            end;
         end loop;
      end;
      return List;
   end if;
   if not UI.Rows.Is_Empty then
      for I in Top (UI, Height - Chrome) .. UI.Rows.Last_Index loop
         declare
            Y : constant Natural := 34 + (I - Top (UI, Height - Chrome)) * 28;
            R : Info_Row renames UI.Rows (I);
            Active : constant Boolean :=
              (UI.Panel = Remapping or else (R.Kind /= Quit and then
                 Enabled (S, (Kind => R.Kind, Source => S.Id, Target => R.Target, others => <>))));
         begin
            exit when Y + 28 > Height - Footer;
            List.Append (D.Accessibility_Node'
              (Role => (if UI.Panel in Playlist | Recents | Formats | Information then D.Role_List_Item
                         else D.Role_Button),
               Selected => R.Kind = Select_Item and R.Target = Videolib.Tick (S.Occurrence),
               Name => R.Name, X => 0, Y => Y, Enabled => Active or R.Kind = Quit,
               Description => To_Unbounded_String (if I = UI.Cursor then Panel_Title (UI, Width) else ""),
               Width => Width, Height => 28, Focused => I = UI.Cursor));
         end;
      end loop;
      Footer_Actions;
      return List;
   elsif UI.Editing then
      for Key in Settings.Field loop
         declare
            Y : constant Integer := 34 + (Settings.Field'Pos (Key) - Row_Start (UI, Height - Chrome)) * 28;
         begin
            if Y >= 34 and then Y + 28 <= Height - Footer then
               declare
                  Label : constant String := Settings.Label (UI.Draft, Key);
                  Divider : constant Positive := Ada.Strings.Fixed.Index (Label, "   ");
                  Caption : constant String := Label (1 .. Divider - 1);
                  Value : constant String := Label (Divider + 3 .. Label'Last);
                  Switch : constant Boolean := Settings.Is_Switch (Key);
                  Steps : constant Boolean := not Behind and not Switch and Width >= 400;
                  Split : constant Natural := Width * 3 / 5;
               begin
                  List.Append (D.Accessibility_Node'
                    (Role => (if Switch then D.Role_Check_Box else D.Role_Button),
                     Name => To_Unbounded_String (if Behind then Label else Caption),
                     Description => To_Unbounded_String (Value),
                     X => 0, Y => Y, Width => (if Steps then Split else Width), Height => 28,
                     Selected => Switch and Settings.Get (UI.Draft, Key) = 1, Focused => Key = UI.Selected,
                     others => <>));
                  if Steps then
                     for Forward in Boolean loop
                        List.Append (D.Accessibility_Node'
                          (Role => D.Role_Button, Name => To_Unbounded_String
                             (Text (if Forward then "step.next" else "step.previous") & " " & Caption),
                           Description => To_Unbounded_String (Value),
                           X => (if Forward then Width - 36 else Split), Y => Y, Width => 24, Height => 28,
                           others => <>));
                     end loop;
                  end if;
               end;
            end if;
         end;
      end loop;
      Footer_Actions;
      return List;
   end if;
   if Length (UI.Confirmation) > 0 then
      List.Append (D.Accessibility_Node'
        (Role => D.Role_List_Item, Name => Text ("replace") & " " & UI.Output_Path,
         Width => Width, Height => 96, Focused => True, others => <>));
      for Replace in Boolean loop
         List.Append (D.Accessibility_Node'
           (Role => D.Role_Button, Name => To_Unbounded_String
              (Text (if Replace then "dialog.replace" else "dialog.cancel")),
            X => (if Replace then Width / 2 else 0), Y => 96, Width => Width / 2, Height => 28, others => <>));
      end loop;
      return List;
   end if;
   if UI.Input /= None then
      declare
         Prompt_Name : constant String := Text
           (case UI.Input is
               when File_Name => "open", when Additional => "add", when Device_Name => "device",
               when Subtitle_Name => "subtitle", when others => "save");
      begin
         List.Append (D.Accessibility_Node'
           (Role => (if UI.Mark_Count > 0 then D.Role_Button else D.Role_Text_Input),
            Name => To_Unbounded_String (if UI.Mark_Count > 0 then Text ("picker.confirm") & UI.Mark_Count'Image
                                         else Prompt_Name & " " & To_String (UI.Name)),
            Description => To_Unbounded_String (Status_Line (S, UI)),
            Width => Width, Height => 34, Focused => UI.Picker.Selected = 0, others => <>));
         if UI.Input = Device_Name and not S.Audible then
            List.Append (D.Accessibility_Node'
              (Role => D.Role_Status, Name => To_Unbounded_String (Text ("sink.clear")),
               X => 0, Y => 38, Width => Width, Height => 22, others => <>));
         else
            List.Append (D.Accessibility_Node'
              (Role => D.Role_Status, Name => (if UI.Scanning then To_Unbounded_String (Text ("state.OPENING"))
                                               elsif UI.Input = Device_Name then
                                                 To_Unbounded_String (Device_Label (S, UI))
                                               else UI.Picker.Folder),
               X => 0, Y => 38, Width => Width, Height => 22, others => <>));
            for I in First_Row (UI, Height - Chrome) .. UI.Picker.Rows.Last_Index loop
               declare
                  Y : constant Natural := 66 + (I - First_Row (UI, Height - Chrome)) * 26;
               begin
                  exit when Y + 26 > Height - Footer;
                  List.Append (D.Accessibility_Node'
                    (Role => D.Role_List_Item, Name => To_Unbounded_String (UI.Picker.Rows.Element (I)),
                     X => 0, Y => Y, Width => Width, Height => 26, Selected => UI.Marked (I) or I = UI.Picker.Selected,
                     Focused => I = UI.Picker.Selected, others => <>));
               end;
            end loop;
         end if;
      end;
      return List;
   end if;
   for B in Tile loop
      List.Append (D.Accessibility_Node'
        (Role => D.Role_Button, Name => To_Unbounded_String (Label (B, S)),
         Description => To_Unbounded_String (Hint (B, S)),
         X => Left (B, Width), Y => Baseline (B, Height), Width => Cell (B, Width), Height => 30,
         Selected => (B = Mute_Button and S.Muted) or (B = Caption and S.Captions)
           or (B = Full and UI.Fullscreen) or (B = Toggle and S.State = Playing),
         Enabled => Available (B, S), Focused => UI.Keyboard and UI.Focus = B));
   end loop;
   List.Append (D.Accessibility_Node'
     (Role => D.Role_Slider, Name => To_Unbounded_String (Text ("timeline")),
      Description => To_Unbounded_String (Clock_Text (S.Position) & " /" & Clock_Text (S.Length)),
      X => 0, Y => Height - Footer - 5, Width => Width, Height => 15,
      Enabled => Available (Scrubber, S), Focused => UI.Keyboard and UI.Focus = Scrubber, others => <>));
   List.Append (D.Accessibility_Node'
     (Role => D.Role_Status, Name => To_Unbounded_String (Status_Line (S, UI)),
      Description => (if S.Count = 0 then To_Unbounded_String (Text ("empty") & " " & Text ("hint"))
                      else S.Index'Image & " /" & S.Count'Image & " " & S.Title),
      X => 0, Y => Height - Footer + 11,
      Width => Width, Height => 22, others => <>));
   if Show_Tabs (UI) then
      declare
         L : constant Strip_Layout := Strip_At (S, UI, Width);
         Size : constant Positive := L.Size;
         Close : constant Natural := (if Size >= 76 then 24 else 0);
         X : Natural := L.Left;
      begin
         for I in L.First .. L.Last loop
            List.Append (D.Accessibility_Node'
              (Role => D.Role_Button, Name => To_Unbounded_String (Tab_Title (S, I)),
               Description => S.Tabs.Names (I), Selected => I = S.Tabs.Active, Enabled => not S.Exporting,
               X => X, Y => 34, Width => Size - Close, Height => Tab_Height, others => <>));
            X := X + Size;
            if Close > 0 then
               List.Append (D.Accessibility_Node'
                 (Role => D.Role_Button, Name => To_Unbounded_String (Text ("tab.close") & " " & Tab_Title (S, I)),
                  Enabled => Enabled (S, (Kind => Close_Tab, Source => S.Id,
                                          Target => Videolib.Tick (I), others => <>)),
                  X => X - Close, Y => 34, Width => Close, Height => Tab_Height, others => <>));
            end if;
         end loop;
         if L.Left > 0 then
            for Back in Boolean loop
               List.Append (D.Accessibility_Node'
                 (Role => D.Role_Button, Name => To_Unbounded_String (Text (if Back then "tab.back" else "tab.on")),
                  Enabled => (if Back then L.First > 1 else L.Last < S.Tabs.Count),
                  X => (if Back then 0 else Width - L.Left), Y => 34, Width => L.Left, Height => Tab_Height,
                  others => <>));
            end loop;
         end if;
         List.Append (D.Accessibility_Node'
           (Role => D.Role_Button, Name => To_Unbounded_String (Text ("tab.new")),
            Enabled => Enabled (S, (Kind => New_Tab, Source => S.Id, others => <>)),
            X => X, Y => 34, Width => 32, Height => Tab_Height, others => <>));
      end;
   end if;
   return List;
end Nodes;
