separate (Movies.GUI.Session.Exercise)
function Tab_Regression return Boolean is
   S : Snapshot renames Model.Status;
   Original : constant Snapshot := S;
   Size : constant Positive := Tab_Width (S, Width);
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
   if not Arrived (2, 2) or else S.Count /= 2 or else S.Tabs.Reopen then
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
   if UI.Popup.Kind /= Tab_Menu or else UI.Popup.Items.Last_Index /= 5 then
      return Rejected;
   end if;
   Press (K.Key_End);
   Batch := Draw (Model, UI, Width, Height, Font);
   Press (K.Enter);
   if not Arrived (1, 1) then
      return Rejected;
   end if;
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
   Accessible_Action ((Kind => A11y.Hosts.Activate_Request, Node => Button_Count + 2, others => <>));
   if not Arrived (Max_Tabs, 1) then
      return Rejected;
   end if;
   Click_Tab (10, True);
   UI.Popup.Index := 4;
   Press (K.Enter);
   return Arrived (1, 1) and then S.Occurrence = Original.Occurrence and then S.Has_Frame;
end Tab_Regression;
