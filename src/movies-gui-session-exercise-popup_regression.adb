separate (Movies.GUI.Session.Exercise)
function Popup_Regression return Boolean is
   procedure Right_Click (X, Y : Natural) is
   begin
      Dispatch ((Click => True, Right_Click => True, Pressed => True, X => Float (X), Y => Float (Y),
                 others => <>));
   end Right_Click;
   procedure Type_Query (Query : String) is
   begin
      for C of Query loop
         Dispatch ((Code => Character'Pos (C), others => <>));
      end loop;
   end Type_Query;
begin
   Width := 240;
   Height := 180;
   for B in Tile loop
      if Hit (Left (B, Width) + 2, Baseline (B, Height) + 2, Width, Height) /= B then
         return Rejected;
      end if;
      Right_Click (Left (B, Width) + 2, Baseline (B, Height) + 2);
      if UI.Popup.Kind /= (case B is
             when Softer | Louder | Mute_Button => Sound,
             when Caption => Subtitles_Menu,
             when Queue_Button | Previous | Following => Queue_Actions,
             when Capture_Button | Details | Full => Picture,
             when others => (if B in Tool then File_Actions else Transport))
      then
         return Rejected;
      end if;
      Press (K.Key_End);
      Batch := Draw (Model, UI, Width, Height, Font);
      for Row of Nodes (Model.Status, UI, Width, Height) loop
         if Row.X + Row.Width > Width or Row.Y + Row.Height > Height then
            return Rejected;
         end if;
      end loop;
      Press (K.Home);
      Press (K.Escape);
   end loop;
   Right_Click (Width - 1, Height - Footer);
   Dispatch ((Wheel => -20, others => <>));
   Dispatch ((Wheel => 1, others => <>));
   if UI.Popup.Kind /= Transport or else UI.Popup.First /= 2 then
      return Rejected;
   end if;
   Dispatch ((Click => True, Pressed => True, X => 0.0, Y => 2.0, others => <>));
   Dispatch ((Click => True, X => 0.0, Y => 2.0, others => <>));
   if UI.Popup.Kind /= Closed or UI.Input /= None then
      return Rejected;
   end if;
   Press (K.F1);
   Dispatch ((Wheel => 3, others => <>));
   if UI.Popup.Index /= 4 or UI.Popup.First /= 4 then
      return Rejected;
   end if;
   Type_Query ("zzzzzzz");
   Press (K.Enter);
   Batch := Draw (Model, UI, Width, Height, Font);
   if UI.Popup.Kind /= Palette or not UI.Popup.Items.Is_Empty then
      return Rejected;
   end if;
   Press (K.Escape);
   Dispatch ((Key => K.P, Primary => True, others => <>));
   Dispatch ((Code => 16#03A9#, others => <>));
   Press (K.Backspace);
   Type_Query ("open_file");
   if UI.Popup.Items.Is_Empty or else UI.Popup.Items.First_Element.Id /= K.Key'Pos (K.O) then
      return Rejected;
   end if;
   Press (K.Enter);
   if UI.Input /= File_Name then
      return Rejected;
   end if;
   Press (K.Escape);
   Width := 960;
   Height := 600;
   Press (K.F1);
   declare
      use type D.Accessibility_Role;
      List : constant D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
      Close : constant D.Accessibility_Node := List.Last_Element;
   begin
      if List.First_Element.Role /= D.Role_Dialog or else List.First_Element.Width /= 768
        or else Close.Role /= D.Role_Button or else Close.Name /= Text ("close")
        or else (for all Row of List => Row.Role /= D.Role_List_Item or Length (Row.Description) = 0)
      then
         return Rejected;
      end if;
      for Row of List loop
         if Row.Role = D.Role_Text_Input then
            Dispatch ((Click => True, X => Float (Row.X + 2), Y => Float (Row.Y + 2), others => <>));
         end if;
      end loop;
      Dispatch ((Click => True, X => Float (List.First_Element.X + 1), Y => 28.0, others => <>));
      Dispatch ((Wheel => 2, others => <>));
      if UI.Popup.Index /= 3 or UI.Popup.First /= 1 then
         return Rejected;
      end if;
      for Row of List loop
         if Row.Role = D.Role_List_Item and Row.Selected then
            Dispatch ((Motion => True, X => Float (Row.X + 1), Y => Float (Row.Y + 1), others => <>));
            exit;
         end if;
      end loop;
      if UI.Popup.Index /= 3 then
         return Rejected;
      end if;
      Press (K.Home);
      Press (K.Page_Down);
      Press (K.Up);
      Batch := Draw (Model, UI, Width, Height, Font);
      if UI.Popup.First /= 2 or else Batch.Vertices.Is_Empty then
         return Rejected;
      end if;
      Dispatch ((Click => True, X => Float (Close.X + 1), Y => Float (Close.Y + 1), others => <>));
      if UI.Popup.Kind /= Closed then
         return Rejected;
      end if;
      Press (K.F1);
      Type_Query ("Ctrl+T");
      if UI.Popup.Items.Is_Empty or else
        UI.Popup.Items.First_Element.Id /= K.Key'Pos (Settings.Command_Keys (Settings.Create_Tab))
      then
         return Rejected;
      end if;
      Press (K.Escape);
      Press (K.F1);
      Type_Query ("open file");
      Dispatch ((Key => K.Backspace, Primary => True, others => <>));
      if UI.Popup.Query /= "open " then
         return Rejected;
      end if;
      Accessible_Action ((Kind => A11y.Hosts.Activate_Request,
                          Node => Nodes (Model.Status, UI, Width, Height).Last_Index, others => <>));
      if UI.Popup.Kind /= Closed then
         return Rejected;
      end if;
   end;
   Press (K.F1);
   declare
      use type D.Accessibility_Role;
   begin
      for Row of Nodes (Model.Status, UI, Width, Height) loop
         if Row.Role = D.Role_List_Item and Row.Selected then
            Dispatch ((Click => True, Pressed => True, X => Float (Row.X + 10), Y => Float (Row.Y + 2),
                       others => <>));
            if UI.Popup.Kind /= Palette then
               return Rejected;
            end if;
            Dispatch ((Click => True, X => Float (Row.X + 10), Y => Float (Row.Y + Row.Height - 2), others => <>));
            exit;
         end if;
      end loop;
      if UI.Input /= File_Name then
         return Rejected;
      end if;
      Press (K.Escape);
   end;
   Dispatch ((Key => K.F10, Shift => True, others => <>));
   if UI.Popup.Kind /= Canvas then
      return Rejected;
   end if;
   declare
      R : constant D.Accessibility_Node := Nodes (Model.Status, UI, Width, Height).First_Element;
   begin
      Dispatch ((Click => True, X => Float (R.X + 2), Y => Float (R.Y + 2), others => <>));
   end;
   if UI.Input /= File_Name then
      return Rejected;
   end if;
   Press (K.Escape);
   Pending.Clear;
   Glfw.Open_Requests.Add ("https://example.invalid/a.mkv");
   Glfw.Open_Requests.Add ("first movie.mkv");
   Glfw.Open_Requests.Add ("second movie.mkv");
   Receive_Documents;
   if Pending.Last_Index /= 2 or else Pending.First_Element /= "first movie.mkv"
     or else Pending.Last_Element /= "second movie.mkv" or else Append_Only
   then
      return Rejected;
   end if;
   Desktop_Choice (Ada.Directories.Current_Directory);
   Check_Folder;
   if not Pending.Is_Empty or UI.Input /= File_Name or UI.Picker.Folder /= Ada.Directories.Current_Directory then
      return Rejected;
   end if;
   Press (K.Escape);
   Press (K.F1);
   Type_Query ("settings_panel");
   Press (K.Enter);
   if not UI.Editing then
      return Rejected;
   end if;
   Dispatch ((Key => K.Comma, Primary => True, others => <>));
   if UI.Editing then
      return Rejected;
   end if;
   Press (K.F1);
   Type_Query ("open_file");
   Press (K.Enter);
   if UI.Input /= File_Name then
      return Rejected;
   end if;
   UI.Picker.Rows.Clear;
   UI.Picker.Folder := To_Unbounded_String (Ada.Directories.Current_Directory);
   UI.Picker.Rows.Append ("one.mp4");
   UI.Picker.Rows.Append ("two.mp4");
   UI.Picker.Rows.Append ("three.mp4");
   Dispatch ((Click => True, Y => 70.0, Primary => True, others => <>));
   Dispatch ((Click => True, Y => 122.0, Shift => True, others => <>));
   Batch := Draw (Model, UI, Width, Height, Font);
   if UI.Mark_Count /= 3 or Batch.Vertices.Is_Empty then
      return Rejected;
   end if;
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 1, others => <>));
   if Pending.Last_Index /= 3 or Append_Only or UI.Input /= None then
      return Rejected;
   end if;
   Pending.Clear;
   UI.Input := Additional;
   UI.Picker.Selected := 2;
   Dispatch ((Key => K.Space, Primary => True, others => <>));
   Dispatch ((Key => K.Space, Primary => True, others => <>));
   if UI.Mark_Count /= 0 then
      return Rejected;
   end if;
   Dispatch ((Key => K.I, Primary => True, others => <>));
   if UI.Mark_Count /= 3 then
      return Rejected;
   end if;
   Dispatch ((Key => K.L, Primary => True, others => <>));
   if UI.Mark_Count /= 0 or UI.Picker.Selected /= 0 then
      return Rejected;
   end if;
   Dispatch ((Key => K.A, Primary => True, others => <>));
   Dispatch ((Key => K.A, Primary => True, Shift => True, others => <>));
   if UI.Mark_Count /= 0 then
      return Rejected;
   end if;
   Dispatch ((Key => K.A, Primary => True, others => <>));
   Dispatch ((Click => True, Y => 10.0, others => <>));
   if not Append_Only or Pending.Last_Index /= 3 then
      return Rejected;
   end if;
   Append_Only := False;
   Pending := Paths;
   Next := 1;
   UI.Picker := (others => <>);
   UI.Hover := Close_Button;
   UI.Tip := True;
   Batch := Draw (Model, UI, 240, 180, Font);
   UI.Hover := Preferences;
   Batch := Draw (Model, UI, Width, Height, Font);
   UI.Tip := False;
   UI.Hover := Scrubber;
   Dispatch ((Key => K.Comma, Primary => True, others => <>));
   Press (K.F11);
   if not UI.Fullscreen or not UI.Editing then
      return Rejected;
   end if;
   Press (K.F11);
   Press (K.F7);
   if Settings.Get (UI.Draft, Settings.Theme) /= 1 then
      return Rejected;
   end if;
   Press (K.Space);
   Dispatch ((Key => K.Tab, Primary => True, others => <>));
   if UI.Editing or UI.Panel /= Remapping then
      return Rejected;
   end if;
   Dispatch ((Key => K.Tab, Primary => True, Shift => True, others => <>));
   if not UI.Editing or Settings.Get (UI.Draft, Settings.Theme) /= 2 then
      return Rejected;
   end if;
   Dispatch ((Wheel => 1, others => <>));
   if UI.Selected /= Settings.Zoom then
      return Rejected;
   end if;
   Dispatch ((Wheel => -1, others => <>));
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request,
                       Node => Nodes (Model.Status, UI, Width, Height).Last_Index - 1, others => <>));
   if UI.Editing or UI.Selected /= Settings.Theme then
      return Rejected;
   end if;
   Press (K.F1);
   Press (K.Page_Down);
   Press (K.Page_Up);
   Press (K.Key_End);
   Press (K.Down);
   if UI.Popup.Index /= 1 then
      return Rejected;
   end if;
   Press (K.F3);
   if UI.Panel /= Remapping or UI.Rows.Is_Empty then
      return Rejected;
   end if;
   Press (K.Escape);
   return True;
end Popup_Regression;
