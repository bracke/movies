with Ada.Characters.Handling;
separate (Movies.GUI)
procedure Populate (P : in out Popup_State; S : Snapshot) is
   use Settings;
   Items : Search.Item_Vectors.Vector;
   procedure Add (Code : K.Key; Name, Identifier, Hint : String) is
   begin
      Items.Append (Search.Item'
        (Id => K.Key'Pos (Code), Identifier => To_Unbounded_String (Identifier),
         Description => (if P.Kind = Palette then
                            To_Unbounded_String (Text ("palette." & Ada.Characters.Handling.To_Lower (Identifier)))
                         else Null_Unbounded_String),
         Label => To_Unbounded_String (Name), Shortcut => To_Unbounded_String (Hint),
         Enabled => Allowed (S, Code), others => <>));
   end Add;
   procedure Include (Cmd : Shortcut) is
      Name : constant String :=
        (case Cmd is
            when Settings.Toggle => Label (Toggle, S),
            when Mute => Label (Mute_Button, S),
            when others => Settings.Caption (Cmd));
   begin
      Add (Command_Keys (Cmd), Name, Cmd'Image, Binding (S.Prefs, Cmd));
   end Include;
   procedure Group (First, Last : Shortcut) is
   begin
      for Cmd in First .. Last loop
         Include (Cmd);
      end loop;
   end Group;
begin
   case P.Kind is
      when Closed | Queue_Row | Inspector_Row | Tab_Menu => return;
      when Palette => Group (Shortcut'First, Shortcut'Last);
      when File_Actions =>
         Group (Open_File, Capture); Include (Queue); Include (Create_Tab); Include (Open_New); Include (Restore_Tab);
      when Queue_Actions =>
         Include (Queue); Include (Add_File); Group (Settings.Previous, Settings.Following);
         Group (Earlier, Remove); Include (Settings.Repeat_Mode);
      when Picture =>
         Group (Video_Track, Fullscreen); Include (Capture); Include (Inspector);
      when Sound =>
         Group (Audio_Track, Settings.Louder);
      when Subtitles_Menu =>
         Group (Captions, Load_Text);
      when Transport =>
         Group (Settings.Toggle, Settings.Repeat_Mode);
      when Canvas =>
         if S.Count = 0 then
            Group (Open_File, Recent);
         else
            Include (Settings.Toggle); Include (Settings.Halt); Include (Fullscreen);
            Include (Zoom_Mode); Include (Turn); Include (Capture);
            Include (Audio_Track); Include (Captions); Include (Load_Text);
            Include (Inspector); Include (Queue); Include (Open_File); Include (Close_File);
         end if;
   end case;
   if P.Kind /= Palette then
      Add (K.F1, Text ("commands"), "palette", "Ctrl+P");
      Include (Settings_Panel);
   end if;
   if P.Kind in Palette | Canvas | File_Actions then
      Add (K.F3, Text ("shortcuts.button"), "shortcuts", "F3");
      Add (K.F12, Text ("formats.button"), "formats", "Ctrl+F1");
      if P.Kind /= Palette then
         Include (Exit_App);
      end if;
   end if;
   P.Items := Search.Search (To_String (P.Query), Items, Folding.Fold_Case'Access);
   P.Index := 1;
   P.First := 1;
   if P.Kind /= Palette then
      for I in 1 .. P.Items.Last_Index loop
         if P.Items (I).Enabled then
            P.Index := I;
            exit;
         end if;
      end loop;
   end if;
end Populate;
