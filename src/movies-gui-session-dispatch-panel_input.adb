separate (Movies.GUI.Session.Dispatch)
procedure Panel_Input is
begin
   if not UI.Rows.Is_Empty then
      if UI.Panel = Remapping and UI.Assigning then
         if Key = K.Escape then
            UI.Assigning := False;
            UI.Message := Null_Unbounded_String;
         elsif Key /= K.Unknown then
            declare
               Map : Settings.Bindings := Settings.Mapping (UI.Draft);
               Masks : Settings.Masks := Settings.Chords (UI.Draft);
               Selected : constant Settings.Shortcut := Settings.Shortcut'Val (UI.Cursor - 1);
               use type Settings.Shortcut;
            begin
               if not Settings.Allowed (Key, Mods) then
                  UI.Message := To_Unbounded_String (Text ("shortcut.reserved"));
                  return;
               end if;
               for Command in Settings.Shortcut loop
                  if Command /= Selected and Map (Command) = Key and Masks (Command) = Mods then
                     UI.Message := To_Unbounded_String
                       (Text ("shortcut.conflict") & " " & Settings.Caption (Command));
                     return;
                  end if;
               end loop;
               Map (Selected) := Key;
               Masks (Selected) := Mods;
               Settings.Bind (UI.Draft, Map, Masks);
               Shortcuts (UI, Remapping);
            end;
         end if;
         return;
      end if;
      if E.Click and not E.Pressed then
         if Headless then
            Y := Glfw.Size (Height);
         else
            Win.Get_Size (X, Y);
         end if;
         if Y > 0 then
            declare
               Row : constant Integer := Integer (E.Y * Float (Height) / Float (Y)) - 34;
               Pos : constant Integer := Row / 28 + Top (UI, Height - Chrome);
            begin
               if Row in 0 .. ((Height - Chrome) / 28) * 28 - 1 and Pos in 1 .. UI.Rows.Last_Index then
                  UI.Cursor := Pos;
                  Key := K.Enter;
               end if;
            end;
         end if;
      end if;
      if UI.Panel in Playlist | Recents and then E.Primary and then Key = K.Enter
        and then UI.Rows (UI.Cursor).Kind /= Quit
      then
         Open_Row_Tab (UI.Rows.Element (UI.Cursor).Target);
         return;
      elsif UI.Panel = Information and E.Primary and Key = K.C then
         if not Headless then
            W.Clipboard.Set (Win, To_String (UI.Rows (UI.Cursor).Name));
         end if;
         return;
      elsif UI.Panel = Playlist and then (Key = K.Delete or (E.Primary and Key in K.Up | K.Down)) then
         if (Key /= K.Up or UI.Cursor > 1) and (Key /= K.Down or UI.Cursor < UI.Rows.Last_Index) then
            Send ((if Key = K.Delete then Queue_Remove elsif Key = K.Up then Move_Up else Move_Down),
                  Target => UI.Rows (UI.Cursor).Target);
         end if;
         return;
      elsif UI.Panel = Remapping and Key = K.F3 then
         Save_Draft;
         return;
      elsif UI.Panel = Remapping and Key = K.Home then
         Settings.Bind (UI.Draft, Settings.Defaults);
         Shortcuts (UI, Remapping);
         return;
      elsif UI.Panel = Remapping and Key = K.Enter then
         UI.Assigning := True;
         UI.Message := To_Unbounded_String (Text ("shortcut.assign"));
         return;
      else
         case Key is
            when K.F1 | K.Escape => UI.Rows.Clear;
            when K.Space .. K.Grave_Accent | K.F2 | K.F4 .. K.F12 =>
               if Settings.Resolve (S.Prefs, Key, Mods) in K.I | K.V then
                  UI.Rows.Clear;
               end if;
            when K.Home => UI.Cursor := 1;
            when K.Up | K.Down | K.Tab | K.Page_Up | K.Page_Down =>
               declare
                  Jump : constant Positive := (if Key in K.Page_Up | K.Page_Down then (Height - Chrome) / 28 else 1);
                  Back : constant Boolean := Key in K.Up | K.Page_Up or (Key = K.Tab and E.Shift);
               begin
                  UI.Cursor := Integer'Max
                    (1, Integer'Min (UI.Rows.Last_Index, UI.Cursor + (if Back then -Jump else Jump)));
               end;
            when K.Enter =>
               declare
                  R : constant Info_Row := UI.Rows.Element (UI.Cursor);
               begin
                  if R.Kind /= Quit and then
                    Enabled (S, (Kind => R.Kind, Target => R.Target, Source => S.Id, others => <>))
                  then
                     if R.Kind = Open_Recent then
                        Send (R.Kind, To_String (R.Name), R.Target);
                     else
                        Send (R.Kind, Target => R.Target);
                     end if;
                     if not UI.Busy then
                        UI.Rows.Clear;
                     end if;
                  end if;
               end;
            when others => null;
         end case;
         return;
      end if;
   elsif UI.Editing then
      if E.Click and not E.Pressed then
         if Headless then
            X := Glfw.Size (Width);
            Y := Glfw.Size (Height);
         else
            Win.Get_Size (X, Y);
         end if;
         if Y > 0 then
            declare
               Row : constant Integer := Integer (E.Y * Float (Height) / Float (Y)) - 34;
               Pos : constant Integer := Row / 28 + Row_Start (UI, Height - Chrome);
            begin
               if Row in 0 .. (Height - Chrome) / 28 * 28 - 1
                 and Pos in 0 .. Settings.Field'Pos (Settings.Field'Last) then
                  UI.Selected := Settings.Field'Val (Pos);
                  Key := (if E.X * Float (Width) < Float (Width * 3 / 5 + 24) * Float (X)
                          then K.Left else K.Right);
               end if;
            end;
         end if;
      end if;
      case Key is
         when K.Escape => UI.Editing := False;
         when K.Enter =>
            Save_Draft;
         when K.Home =>
            declare
               Defaults : Settings.Values;
            begin
               UI.Draft := Defaults;
            end;
         when K.Up | K.Down | K.Tab =>
            UI.Selected := Settings.Field'Val
              ((Settings.Field'Pos (UI.Selected) + (if Key = K.Up or E.Shift then -1 else 1))
               mod (Settings.Field'Pos (Settings.Field'Last) + 1));
         when K.Space =>
            if UI.Selected not in Settings.Size | Settings.Delay_Ms | Settings.Seek_Seconds |
              Settings.Recent_Limit | Settings.Hide_Seconds | Settings.Retention_Days | Settings.Interface_Scale |
              Settings.Balance | Settings.Audio_Delay | Settings.Frame_Mib | Settings.Subtitle_Kib
              | Settings.Queue_Frames
            then
               Settings.Change (UI.Draft, UI.Selected, True);
            end if;
         when K.Left | K.Right => Settings.Change (UI.Draft, UI.Selected, Key = K.Right);
         when others => null;
      end case;
      return;
   end if;
end Panel_Input;
