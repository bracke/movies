with GNAT.Source_Info;
separate (Movies.GUI.Session)
function Exercise return Outcome is
   function Failure (Location : String := GNAT.Source_Info.Source_Location) return Outcome is
   begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "GUI regression " & Location);
      return Fail;
   end Failure;
   function Rejected (Location : String := GNAT.Source_Info.Source_Location) return Boolean is
   begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Popup regression " & Location);
      return False;
   end Rejected;
   Batch : GPU.Submission_Batch;
   procedure Press (Key : K.Key) is
   begin
      Dispatch ((Key => Key, others => <>));
   end Press;
   procedure Activate_Result (Index : Positive) is
      use type D.Accessibility_Role;
      List : constant D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
   begin
      for I in 1 .. List.Last_Index loop
         if List (I).Role = D.Role_List_Item and then List (I).Name = UI.Popup.Items (Index).Label then
            Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => I, others => <>));
            return;
         end if;
      end loop;
      raise Program_Error with "missing accessible command";
   end Activate_Result;
   function Popup_Regression return Boolean is separate;
   function Valid (Expected : GPU.Image_Status) return Boolean is
   begin
      Batch := Draw (Model, UI, Width, Height, Font);
      return (Batch.Dynamic_First > 0) = (Expected = GPU.Image_Ready)
        and then Batch.Images = Expected and then not Batch.Vertices.Is_Empty
        and then (if UI.Input = None then Nodes (Model.Status, UI, Width, Height).Last_Index >= Button_Count + 1
                  else Nodes (Model.Status, UI, Width, Height).First_Element.Focused);
   end Valid;
   function Tab_Regression return Boolean is separate;
begin
   if not Init (Font) then
      return Skip;
   elsif not Valid (GPU.No_Images) or else not Popup_Regression then
      return Failure;
   end if;
   Dispatch ((Key => K.F1, Primary => True, others => <>));
   if UI.Panel /= Formats or else UI.Rows.Last_Index /= 127 then
      return Failure;
   end if;
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 2, others => <>));
   if UI.Cursor /= 2 then
      return Failure;
   end if;
   Press (K.Page_Down);
   Batch := Draw (Model, UI, Width, Height, Font);
   if UI.Cursor = 1 or Batch.Vertices.Is_Empty then
      return Failure;
   end if;
   Press (K.Escape);
   Dispatch ((Click => True, Right_Click => True,
              X => Float (Width - 10), Y => Float (Height / 2), others => <>));
   if UI.Popup.Kind /= Canvas or else UI.Popup.Items.Is_Empty then
      return Failure;
   end if;
   Press (K.Escape);
   Dispatch ((Key => K.P, Primary => True, others => <>));
   if UI.Popup.Kind /= Palette then
      return Failure;
   end if;
   Activate_Result (3);
   if UI.Popup.Index /= 1 or UI.Popup.Items.Is_Empty then
      return Failure;
   end if;
   Press (K.Down);
   Press (K.Down);
   Press (K.Enter);
   if UI.Popup.Kind /= Palette or else
     (for all Node of Nodes (Model.Status, UI, Width, Height) => not Node.Selected or Node.Enabled)
   then
      return Failure;
   end if;
   for Command in Settings.Shortcut loop
      Press (K.Down);
      Batch := Draw (Model, UI, Width, Height, Font);
      if Batch.Vertices.Is_Empty then
         return Failure;
      end if;
   end loop;
   Press (K.Home);
   Press (K.F3);
   Press (K.Enter);
   Press (K.A);
   if not UI.Assigning or else Length (UI.Message) = 0 then
      return Failure;
   end if;
   Press (K.Tab);
   Press (K.E);
   if UI.Assigning or else Settings.Resolve (UI.Draft, K.E) /= K.O then
      return Failure;
   end if;
   Batch := Draw (Model, UI, Width, Height, Font);
   if Batch.Vertices.Is_Empty then
      return Failure;
   end if;
   Press (K.Enter);
   Dispatch ((Key => K.P, Primary => True, Alt => True, others => <>));
   if UI.Assigning or else Settings.Resolve (UI.Draft, K.P, 5) /= K.O then
      return Failure;
   end if;
   Press (K.Home);
   Dispatch ((Key => K.S, Primary => True, others => <>));
   Press (K.F1);
   Activate_Result (1);
   if UI.Input /= File_Name then
      return Failure;
   end if;
   Press (K.Escape);
   Dispatch ((Key => K.Comma, Primary => True, others => <>));
   if not UI.Editing then
      return Failure;
   end if;
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 1, others => <>));
   Press (K.Left);
   Press (K.Up);
   Press (K.Down);
   Dispatch ((Click => True, Y => 40.0, others => <>));
   for Key in Settings.Field loop
      if Key /= UI.Selected then
         return Failure;
      end if;
      Press (K.Right);
      Batch := Draw (Model, UI, Width, Height, Font);
      if Batch.Vertices.Is_Empty or else
        not (for some Row of Nodes (Model.Status, UI, Width, Height) => Row.Focused)
      then
         return Failure;
      end if;
      Press (K.Left);
      Press (K.Tab);
   end loop;
   declare
      use type D.Accessibility_Role;
   begin
      UI.Selected := Settings.Record_History;
      declare
         Rows : constant D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
         Index : constant Positive := Rows.Last_Index - 3;
      begin
         if Rows (Index).Role /= D.Role_Check_Box or not Rows (Index).Focused
           or Rows (Index).Name /= Text ("pref.record_history")
           or Length (Detail_Of (Rows (Index)).Value) = 0
         then
            return Failure;
         end if;
         Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => Index, others => <>));
         if Nodes (Model.Status, UI, Width, Height).Element (Index).Selected = Rows (Index).Selected then
            return Failure;
         end if;
      end;
      UI.Selected := Settings.Theme;
      Settings.Set (UI.Draft, Settings.Theme, 2);
      Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 2, others => <>));
      if Settings.Get (UI.Draft, Settings.Theme) /= 1 then
         return Failure;
      end if;
      Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 3, others => <>));
      if Settings.Get (UI.Draft, Settings.Theme) /= 2 then
         return Failure;
      end if;
   end;
   Press (K.Home);
   Dispatch ((Key => K.S, Primary => True, others => <>));
   if UI.Editing then
      return Failure;
   end if;
   Dispatch ((Key => K.Comma, Primary => True, others => <>));
   Dispatch ((Click => True, Y => Float (Height - 20), X => Float (Width / 2), others => <>));
   if UI.Editing then
      return Failure;
   end if;
   Dispatch ((Click => True, X => 10.0, Y => 12.0, others => <>));
   Dispatch ((Click => True, Y => 10.0, others => <>));
   Press (K.Down);
   if UI.Input /= File_Name or else not Valid (GPU.No_Images) then
      return Failure;
   end if;
   Dispatch ((Code => 16#03A9#, others => <>));
   declare
      Details : constant D.Accessibility_Detail := Detail_Of
        (Nodes (Model.Status, UI, Width, Height).First_Element);
   begin
      if not Details.Has_Content or Details.Content /= UI.Name or Details.Caret /= 1 then
         return Failure;
      end if;
   end;
   Press (K.Backspace);
   if Length (UI.Name) /= 0 then
      return Failure;
   end if;
   Press (K.Escape);
   Dispatch ((Click => True, Y => 120.0, others => <>));
   Model.Status.Remember := True;
   Press (K.J);
   if UI.Panel /= Recents or else UI.Rows.Last_Index /= 1 or else UI.Rows (1).Name /= Text ("no_recent") then
      return Failure;
   end if;
   Press (K.Escape);
   Bus.Publish_Recent ([Queue_Item'(1, To_Unbounded_String (Paths.First_Element))]);
   Press (K.J);
   if UI.Rows.Last_Index /= 1 or else UI.Rows (1).Kind /= Open_Recent then
      return Failure;
   end if;
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 1, others => <>));
   if not UI.Rows.Is_Empty then
      return Failure;
   end if;
   Bus.Publish_Recent (Queues.Empty_Vector);
   Model.Status.Remember := False;
   Press (K.H);
   Press (K.C);
   Press (K.Tab);
   Press (K.Enter);
   if UI.Input /= File_Name then
      return Failure;
   end if;
   while UI.Scanning loop
      Poll_Folder;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.001;
   end loop;
   if not UI.Picker.Rows.Is_Empty then
      Accessible_Action ((Kind => A11y.Hosts.Focus_Request, Node => 3, others => <>));
      if UI.Picker.Selected /= 1 or else not Nodes (Model.Status, UI, Width, Height).Element (3).Focused then
         return Failure;
      end if;
      Accessible_Action ((Kind => A11y.Hosts.Focus_Request, Node => 1, others => <>));
      if UI.Picker.Selected /= 0 then
         return Failure;
      end if;
   end if;
   Press (K.F5);
   while UI.Scanning loop
      Poll_Folder;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.001;
   end loop;
   --  Navigate to the parent using the actual picker, then type the absolute path.
   Press (K.Down);
   Press (K.Up);
   if not UI.Picker.Rows.Is_Empty and then UI.Picker.Rows.First_Element = "../" then
      Dispatch ((Key => K.Up, Alt => True, others => <>));
      if not UI.Scanning then
         return Failure;
      end if;
   end if;
   UI.Name := To_Unbounded_String (Ada.Directories.Full_Name (Paths.First_Element));
   Press (K.Enter);
   loop
      Model := Bus.Current;
      exit when Model.Status.State in Ready | Failed;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.005;
   end loop;
   if Model.Status.Error /= Videolib.Ok then
      Ada.Text_IO.Put_Line (Diagnostic (Model.Status.Error));
      return Failure;
   end if;
   declare
      use type D.Accessibility_Role;
      Tree : constant D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
   begin
      if Tree (Button_Count).Role /= D.Role_Slider or else Length (Tree (Button_Count).Description) = 0 then
         return Failure;
      end if;
      for B in Tile loop
         if Tree (Tile'Pos (B) + 1).Enabled /= Available (B, Model.Status) then
            return Failure;
         end if;
      end loop;
      if Available (Scrubber, Model.Status) then
         Accessible_Action ((Kind => A11y.Hosts.Focus_Request, Node => Button_Count, others => <>));
         if not Nodes (Model.Status, UI, Width, Height).Element (Button_Count).Focused then
            return Failure;
         end if;
      end if;
   end;
   for Scale in 1 .. 3 loop
      Width := 480 * Scale;
      Height := 270 * Scale;
      if not Valid (GPU.Image_Ready) then
         return Failure;
      end if;
      UI.Fullscreen := True;
      UI.Hidden := True;
      Batch := Draw (Model, UI, Width, Height, Font);
      if Batch.Images /= GPU.Image_Ready or Batch.Overlay_Vertex_Count /= 0 then
         return Failure;
      end if;
      UI.Hidden := False;
      Batch := Draw (Model, UI, Width, Height, Font);
      if Batch.Images /= GPU.Image_Ready or Batch.Overlay_Vertex_Count = 0 then
         return Failure;
      end if;
      UI.Fullscreen := False;
      Press (K.F7);
      Press (K.Z);
      Dispatch ((Key => K.Key_4, Primary => True, others => <>));
      Dispatch ((Click => True, Right_Click => True, X => 10.0, Y => 40.0, others => <>));
      Dispatch ((Key => K.C, Primary => True, others => <>));
      if UI.Popup.Kind /= Closed or UI.Rows.Is_Empty then
         return Failure;
      end if;
      Press (K.Menu);
      if UI.Popup.Kind /= Inspector_Row or else UI.Popup.Items.Is_Empty then
         return Failure;
      end if;
      Press (K.Enter);
      Press (K.Down);
      Press (K.Page_Down);
      Batch := Draw (Model, UI, Width, Height, Font);
      if Batch.Vertices.Is_Empty or else
        not (for some Row of Nodes (Model.Status, UI, Width, Height) => Row.Focused)
      then
         return Failure;
      end if;
      Press (K.Page_Up);
      Press (K.Home);
      Dispatch ((Click => True, Y => 40.0, others => <>));
      Press (K.Escape);
      Press (K.V);
      Batch := Draw (Model, UI, Width, Height, Font);
      if UI.Rows.Last_Index /= Model.Status.Count or Batch.Vertices.Is_Empty then
         return Failure;
      end if;
      Dispatch ((Right_Click => True, Click => True, X => 20.0, Y => 40.0, others => <>));
      Batch := Draw (Model, UI, Width, Height, Font);
      if UI.Popup.Kind /= Queue_Row or else UI.Popup.Occurrence /= UI.Rows (1).Target
        or else UI.Popup.Items (2).Enabled or else Batch.Vertices.Is_Empty
      then
         return Failure;
      end if;
      Press (K.Escape);
      Press (K.Escape);
   end loop;
   if Model.Status.Length.Known and then Model.Status.Length.Value > 0 and then Model.Status.Seekable then
      Dispatch ((Click => True, Pressed => True, Y => Float (Height - Footer + 2), others => <>));
      if not UI.Dragging or else not Valid (GPU.Image_Ready) then
         return Failure;
      end if;
      Press (K.Escape);
      if UI.Dragging or UI.Target.Known or UI.Preview.Frame.Width /= 0 or not UI.Suppress_Release then
         return Failure;
      end if;
      Dispatch ((Click => True, Y => 10.0, others => <>));
      if not UI.Rows.Is_Empty or UI.Suppress_Release then
         return Failure;
      end if;
      Dispatch ((Click => True, Pressed => True, Y => Float (Height - Footer + 2), others => <>));
      Dispatch ((Click => True, Y => Float (Height - Footer + 2), others => <>));
      if UI.Dragging then
         return Failure;
      end if;
   end if;
   Dispatch ((Key => K.S, Primary => True, Shift => True, others => <>));
   if Captured.Width = 0 or else not Valid (GPU.No_Images) then
      return Failure;
   end if;
   UI.Confirmation := To_Unbounded_String ("expired");
   UI.Output_Path := To_Unbounded_String ("previous.png");
   Press (K.Enter);
   Confirm_After := Clock + Milliseconds (500);
   Dispatch ((Click => True, Pressed => True, X => Float (Width - 10), Y => 100.0, others => <>));
   Dispatch ((Click => True, X => Float (Width - 10), Y => 100.0, others => <>));
   Dispatch ((Key => K.F4, Alt => True, others => <>));
   Dispatch ((Key => K.F4, Shift => True, others => <>));
   Dispatch ((Click => True, X => Float (Width - 10), Y => 100.0, others => <>));
   if Length (UI.Confirmation) = 0 or else not Valid (GPU.No_Images) then
      return Failure;
   end if;
   Dispatch ((Click => True, X => 10.0, Y => 100.0, others => <>));
   if Length (UI.Confirmation) > 0 then
      return Failure;
   end if;
   UI.Confirmation := To_Unbounded_String ("expired");
   UI.Output_Path := To_Unbounded_String ("previous.png");
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => 2, others => <>));
   if Length (UI.Confirmation) /= 0 or UI.Input /= PNG_Name then
      return Failure;
   end if;
   Press (K.Escape);
   Press (K.R);
   Press (K.A);
   if UI.Input /= Additional then
      return Failure;
   end if;
   Press (K.Escape);
   Press (K.L);
   if UI.Input /= Subtitle_Name then
      return Failure;
   end if;
   Press (K.Escape);
   Dispatch ((Key => K.Right, Primary => True, others => <>));
   Dispatch ((Key => K.Left, Primary => True, others => <>));
   Dispatch ((Key => K.Tab, Shift => True, others => <>));
   if Model.Status.Length.Known and then Model.Status.Length.Value > 0 then
      Dispatch ((Click => True, Y => Float (Height - Footer + 2), others => <>));
   end if;
   if Model.Status.Chapter_Count > 0 and Model.Status.Seekable then
      Dispatch ((Key => K.Key_4, Primary => True, others => <>));
      for I in 1 .. UI.Rows.Last_Index loop
         exit when UI.Rows (I).Kind = Seek_To;
         Press (K.Down);
      end loop;
      if UI.Rows (UI.Cursor).Kind /= Seek_To then
         return Failure;
      end if;
      Press (K.Menu);
      Press (K.Enter);
      if not UI.Rows.Is_Empty then
         return Failure;
      end if;
   end if;
   Dispatch ((Key => K.S, Primary => True, others => <>));
   Pending := Paths;
   Next := 1;
   Append_Only := True;
   Press (K.X);
   if not Pending.Is_Empty or Append_Only then
      return Failure;
   end if;
   loop
      Model := Bus.Current;
      exit when Model.Status.State = Stopped;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.005;
   end loop;
   --  Disabled transport actions must leave a stopped player stopped.
   declare
      Disabled : constant array (Positive range <>) of K.Key :=
        [K.Comma, K.Period, K.Left, K.Right, K.Home, K.G, K.K, K.U, K.Y, K.M,
                           K.Minus, K.Equal, K.Left_Bracket, K.Right_Bracket, K.D, K.S,
                           K.B, K.N, K.Up, K.Down, K.J];
   begin
      for Key of Disabled loop
         Press (Key);
      end loop;
   end;
   if UI.Input /= None or else Bus.Current.Status.State /= Stopped then
      return Failure;
   end if;
   Ada.Text_IO.Put_Line (To_String (Model.Status.Details));
   Dispatch ((Click => True, X => Float (Width - 10), Y => 12.0, others => <>));
   loop
      Model := Bus.Current;
      exit when Model.Status.State = Empty;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.005;
   end loop;
   Press (K.O);
   UI.Name := To_Unbounded_String (Ada.Directories.Full_Name (Paths.First_Element));
   Press (K.Enter);
   loop
      Model := Bus.Current;
      exit when Model.Status.State = Ready;
      if Clock > Deadline or Model.Status.State = Failed then
         return Failure;
      end if;
      delay 0.005;
   end loop;
   if not Tab_Regression then
      return Failure;
   end if;
   Pending := Paths;
   Next := 1;
   Dispatch ((Key => K.W, Primary => True, others => <>));
   if not Pending.Is_Empty then
      return Failure;
   end if;
   loop
      Model := Bus.Current;
      exit when Model.Status.State = Empty;
      if Clock > Deadline then
         return Failure;
      end if;
      delay 0.005;
   end loop;
   Press (K.Q);
   return (if Done and then Valid (GPU.No_Images) then Pass else Fail);
end Exercise;
