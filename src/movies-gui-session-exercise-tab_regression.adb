separate (Movies.GUI.Session.Exercise)
function Tab_Regression return Boolean is
   S : Snapshot renames Model.Status;
   Original : constant Snapshot := S;
   Size : constant Positive := Strip_At (S, UI, Width).Size;
   procedure Shortcut (Key : K.Key; Shift : Boolean := False) is
   begin
      Dispatch ((Key => Key, Primary => True, Shift => Shift, others => <>));
   end Shortcut;
   function Arrived (Count, Active : Positive) return Boolean is
   begin
      loop
         Model := Bus.Current;
         exit when S.Tabs.Count = Count and S.Tabs.Active = Active;
         if Clock > Deadline then
            return Rejected;
         end if;
         delay 0.001;
      end loop;
      return S.Error = Videolib.Ok;
   end Arrived;
   procedure Click_Tab (X : Natural; Right : Boolean := False) is
   begin
      Dispatch ((Click => True, Right_Click => Right, X => Float (X), Y => 46.0, others => <>));
   end Click_Tab;
begin
   --  Cancelling a drag and a remap must leave the movie and its shortcuts untouched.
   Dispatch ((Click => True, Pressed => True, X => 15.0, Y => 46.0, others => <>));
   Dispatch ((Motion => True, X => 45.0, Y => 60.0, others => <>));
   Press (K.Escape);
   if UI.Drag_Tab /= 0 or UI.Press_Tab /= 0 then
      return Rejected;
   end if;
   Press (K.F3);
   UI.Cursor := Settings.Shortcut'Pos (Settings.Create_Tab) + 1;
   Press (K.Enter);
   Press (K.Escape);
   if UI.Assigning or UI.Rows.Is_Empty then
      return Rejected;
   end if;
   Press (K.Escape);
   UI.Keyboard := True;
   UI.Focus := Open_Button;
   Press (K.Menu);
   for I in 1 .. UI.Popup.Items.Last_Index loop
      if UI.Popup.Items (I).Id = K.Key'Pos (K.F12) then
         UI.Popup.Index := I;
         exit;
      end if;
   end loop;
   Press (K.Enter);
   Press (K.Escape);
   UI.Focus := Scrubber;
   Press (K.Menu);
   for I in 1 .. UI.Popup.Items.Last_Index loop
      if UI.Popup.Items (I).Id = K.Key'Pos (K.F1) then
         UI.Popup.Index := I;
         exit;
      end if;
   end loop;
   Press (K.Enter);
   Press (K.Escape);
   UI.Keyboard := False;
   Shortcut (K.O, True);
   if not UI.Open_Separately or else UI.Input /= File_Name then
      return Rejected;
   end if;
   Press (K.Escape);
   Shortcut (K.T);
   if not Arrived (2, 2) or else S.State /= Empty or else S.Count /= 0 or else Model.Frame.Width /= 0 then
      return Rejected;
   end if;
   Send (Open_Files, Paths.First_Element);
   Send (Queue_Add, Paths.First_Element);
   loop
      Model := Bus.Current;
      exit when S.State = Ready and S.Count = 2;
      if Clock > Deadline or S.State = Failed then
         return Rejected;
      end if;
      delay 0.001;
   end loop;
   Dispatch ((Click => True, Pressed => True, X => Float (Size + 10), Y => 46.0, others => <>));
   Dispatch ((Motion => True, X => 10.0, Y => 46.0, others => <>));
   Batch := Draw (Model, UI, Width, Height, Font);
   Click_Tab (10);
   if not Arrived (2, 1) or else S.Count /= 2 then
      return Rejected;
   end if;
   Dispatch ((Click => True, Pressed => True, X => 10.0, Y => 46.0, others => <>));
   Click_Tab (Size + 10);
   if not Arrived (2, 2) or else S.Count /= 2 then
      return Rejected;
   end if;
   Dispatch ((Motion => True, X => Float (Size + 10), Y => 46.0, others => <>));
   UI.Tip := True;
   Batch := Draw (Model, UI, Width, Height, Font);
   Batch := Draw (Model, UI, 240, 180, Font);
   UI.Tip := False;
   --  Move the current queue occurrence down and back up from the queue panel.
   Press (K.V);
   Press (K.Menu);
   UI.Popup.Index := 3;
   Press (K.Enter);
   loop
      Model := Bus.Current;
      exit when S.Index = 2;
      if Clock >= Deadline then
         return Rejected;
      end if;
      delay 0.001;
   end loop;
   Press (K.Escape);
   Press (K.V);
   Shortcut (K.Up);
   loop
      Model := Bus.Current;
      exit when S.Index = 1;
      if Clock >= Deadline then
         return Rejected;
      end if;
      delay 0.001;
   end loop;
   Press (K.V);
   Shortcut (K.Tab, True);
   if not Arrived (2, 1) or else S.Occurrence /= Original.Occurrence or else S.Count /= Original.Count
     or else S.Id.Session = Original.Id.Session or else not S.Has_Frame or else not Valid (GPU.Image_Ready)
   then
      return Rejected;
   end if;
   Shortcut (K.Page_Down);
   if not Arrived (2, 2) or else S.Count /= 2 or else S.Occurrence = Original.Occurrence then
      return Rejected;
   end if;
   Shortcut (K.Tab);
   if not Arrived (2, 1) then
      return Rejected;
   end if;
   Shortcut (K.Page_Up);
   if not Arrived (2, 2) then
      return Rejected;
   end if;
   Shortcut (K.W);
   if not Arrived (1, 1) or else not S.Tabs.Reopen then
      return Rejected;
   end if;
   Shortcut (K.T, True);
   if not Arrived (2, 2) or else S.Count /= 2 or else not S.Tabs.Reopen then
      return Rejected;
   end if;
   Click_Tab (10);
   if not Arrived (2, 1) then
      return Rejected;
   end if;
   Click_Tab (2 * Size - 10);
   if not Arrived (1, 1) or else S.Occurrence /= Original.Occurrence then
      return Rejected;
   end if;
   Click_Tab (Size + 10);
   if not Arrived (2, 2) then
      return Rejected;
   end if;
   Click_Tab (10, True);
   if UI.Popup.Kind /= Tab_Menu or else UI.Popup.Items.Last_Index /= 6 then
      return Rejected;
   end if;
   UI.Popup.Index := 5;
   Batch := Draw (Model, UI, Width, Height, Font);
   Press (K.Enter);
   if not Arrived (1, 1) then
      return Rejected;
   end if;
   Press (K.V);
   Shortcut (K.Enter);
   if not Arrived (2, 2) or else S.Count /= 1 then
      return Rejected;
   end if;
   Dispatch ((Click => True, Middle_Click => True, Pressed => True,
              X => Float (Size + 10), Y => 46.0, others => <>));
   if not Arrived (1, 1) then
      return Rejected;
   end if;
   Press (K.V);
   Press (K.Menu);
   UI.Popup.Index := 5;
   Press (K.Enter);
   if not Arrived (2, 2) or else S.Count /= 1 then
      return Rejected;
   end if;
   Shortcut (K.Tab);
   if not Arrived (2, 1) then
      return Rejected;
   end if;
   Dispatch ((Key => K.R, Primary => True, Alt => True, others => <>));
   if not Arrived (1, 1) then
      return Rejected;
   end if;
   Shortcut (K.P);
   if not (for some Item of UI.Popup.Items => Item.Id = K.Key'Pos (K.F13)) then
      return Rejected;
   end if;
   Press (K.Escape);
   for I in 2 .. Max_Tabs loop
      Accessible_Action ((Kind => A11y.Hosts.Activate_Request,
                          Node => Nodes (S, UI, Width, Height).Last_Index, others => <>));
      if not Arrived (I, I) then
         return Rejected;
      end if;
   end loop;
   Batch := Draw (Model, UI, 240, 180, Font);
   if Nodes (S, UI, 240, 180).Last_Element.Enabled then
      return Rejected;
   end if;
   Dispatch ((Wheel => -1, X => 40.0, Y => 46.0, others => <>));
   if UI.First_Tab = 0 or else Strip_At (S, UI, Width).Last /= Max_Tabs - 1 then
      return Rejected;
   end if;
   Dispatch ((Click => True, Pressed => True, X => 60.0, Y => 48.0, others => <>));
   Dispatch ((Motion => True, X => 8.0, Y => 48.0, others => <>));
   Press (K.Escape);
   Dispatch ((Wheel => 1, X => 40.0, Y => 46.0, others => <>));
   Click_Tab (Width - 8);
   if Strip_At (S, UI, Width).Last /= Max_Tabs then
      return Rejected;
   end if;
   Click_Tab (8);
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request,
                       Node => Nodes (S, UI, Width, Height).Last_Index - 2, others => <>));
   UI.First_Tab := 1;
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => Button_Count + 2, others => <>));
   if not Arrived (Max_Tabs, 1) then
      return Rejected;
   end if;
   Click_Tab (10, True);
   UI.Popup.Index := 4;
   Press (K.Enter);
   if not Arrived (1, 1) or else S.Occurrence /= Original.Occurrence or else not S.Has_Frame then
      return Rejected;
   end if;
   for I in 1 .. 25 loop
      Shortcut (K.T, True);
      if not Arrived (I + 1, I + 1) then
         return Rejected;
      end if;
   end loop;
   if S.Tabs.Reopen then
      return Rejected;
   end if;
   Shortcut (K.Tab);
   if not Arrived (26, 1) then
      return Rejected;
   end if;
   Dispatch ((Key => K.W, Primary => True, Alt => True, others => <>));
   return Arrived (1, 1) and then S.Has_Frame;
end Tab_Regression;
