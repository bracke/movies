separate (Movies.History)
procedure Load_Settings (Item : in out Store; Data : String) is
   D : Tomllib.Documents.Document;
   E : Tomllib.Errors.Error_Info;
   P : Preferences;
   Map : Settings.Bindings := Settings.Defaults;
   Mods : Settings.Masks := Settings.Default_Masks;
   procedure Upgrade_Shortcuts is
      use type Settings.Keys.Key;
      use type Settings.Shortcut;
   begin
      --  Older Movies wrote every shortcut, including unchanged defaults.
      --  Move each default only if its replacement is still free.
      for C in Settings.Shortcut loop
         if Map (C) = Settings.Command_Keys (C) and then Mods (C) = 0 and then
           (for all Other in Settings.Shortcut =>
              Other = C or else Map (Other) /= Settings.Defaults (C)
                or else Mods (Other) /= Settings.Default_Masks (C))
         then
            Map (C) := Settings.Defaults (C);
            Mods (C) := Settings.Default_Masks (C);
         end if;
      end loop;
   end Upgrade_Shortcuts;
begin
   Tomllib.Parsers.Parse (Data, D, E, (Max_Depth => 4, Max_Length => 1_048_576));
   if not Tomllib.Errors.Failed (E) and then D.As_Integer (D.Find ("schema")) = 1 then
      if D.Has (D.Root, "window_width") and then D.Has (D.Root, "window_height") then
         declare
            Width : constant Long_Long_Integer := D.As_Integer (D.Find ("window_width"));
            Height : constant Long_Long_Integer := D.As_Integer (D.Find ("window_height"));
         begin
            if Width in 320 .. 7_680 and Height in 240 .. 4_320 then
               Settings.Resize (P.Display, (Integer (Width), Integer (Height)));
            end if;
         end;
      end if;
      if D.Has (D.Root, "output_id") then
         Settings.Set_Output (P.Display, D.As_String (D.Find ("output_id")));
      end if;
      if D.Has (D.Root, "volume") then
         P.Volume := Natural (D.As_Integer (D.Find ("volume")));
      end if;
      if D.Has (D.Root, "muted") then
         P.Muted := D.As_Boolean (D.Find ("muted"));
      end if;
      for Key in Settings.Stored_Field loop
         declare
            Name : constant String := Ada.Characters.Handling.To_Lower (Key'Image);
         begin
            if D.Has (D.Root, Name) then
               Settings.Set (P.Display, Key, Integer (D.As_Integer (D.Find (Name))));
            end if;
         end;
      end loop;
      for Command in Settings.Shortcut loop
         declare
            Name : constant String := "key_" & Ada.Characters.Handling.To_Lower (Command'Image);
         begin
            if D.Has (D.Root, Name) then
               Settings.Parse (D.As_String (D.Find (Name)), Map (Command), Mods (Command));
            end if;
         end;
      end loop;
      if not D.Has (D.Root, "key_settings_panel") then
         Map (Settings.Settings_Panel) := Settings.Keys.F2;
         Mods (Settings.Settings_Panel) := 0;
         Upgrade_Shortcuts;
      end if;
      Settings.Bind (P.Display, Map, Mods);
      Item.Remember := D.As_Boolean (D.Find ("remember"));
      Item.Prefs := P;
      Item.Settings_OK := True;
   end if;
exception
   when Constraint_Error | Tomllib.Documents.Kind_Error => Item.Settings_OK := False;
end Load_Settings;
