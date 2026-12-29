separate (Movies.GUI.Session)
procedure Accessible_Action (Item : A11y.Hosts.Request) is
   use type A11y.Hosts.Request_Kind, D.Accessibility_Role;
   Visible : constant D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
   Activate : constant Boolean := Item.Kind = A11y.Hosts.Activate_Request;
begin
   if Saving or else Item.Node not in 1 .. Visible.Last_Index or else not Visible (Item.Node).Enabled or else
     (not Headless and then
        (Item.Node > Last_Nodes.Last_Index or else Visible (Item.Node).Name /= Last_Nodes (Item.Node).Name
         or else Visible (Item.Node).Role /= Last_Nodes (Item.Node).Role))
   then
      return;
   end if;
   if not Headless then
      Win.Dirty := True;
   end if;
   if UI.Popup.Kind /= Closed then
      if UI.Popup.Kind = Palette and then Visible (Item.Node).Role = D.Role_Button and then Activate then
         Dispatch ((Key => K.Escape, others => <>));
      elsif Visible (Item.Node).Role in D.Role_Menu_Item | D.Role_List_Item then
         declare
            L : constant Popup_Layout := Layout (UI.Popup, Width, Height);
         begin
            UI.Popup.Index := L.First + (Visible (Item.Node).Y - L.Y - L.Header) / L.Row_Size;
         end;
         if Activate then
            Dispatch ((Key => K.Enter, others => <>));
         end if;
      end if;
   elsif Dialog (UI) and then Visible (Item.Node).Y = Height - 36 then
      if Activate and not UI.Assigning then
         Dispatch ((Key => Dialog_Key (UI, Item.Node + 2 - Visible.Last_Index), others => <>));
      end if;
   elsif not UI.Rows.Is_Empty then
      UI.Cursor := Top (UI, Height - Chrome) + Item.Node - 1;
      if Activate then
         Dispatch ((Key => K.Enter, others => <>));
      end if;
   elsif UI.Editing then
      UI.Selected := Settings.Field'Val
        (Row_Start (UI, Height - Chrome) + (Visible (Item.Node).Y - 34) / 28);
      if Activate then
         Settings.Change (UI.Draft, UI.Selected, Visible (Item.Node).X /= Width * 3 / 5);
      end if;
   elsif Length (UI.Confirmation) > 0 then
      if Activate and Item.Node in 2 .. 3 then
         Dispatch ((Key => (if Item.Node = 3 then K.F4 else K.Escape), others => <>));
      end if;
   elsif UI.Input /= None then
      if Item.Node = 1 and Activate and UI.Mark_Count > 0 then
         Dispatch ((Key => K.Enter, others => <>));
      elsif Item.Node = 1 then
         UI.Picker.Selected := 0;
      elsif Item.Node >= 3 then
         UI.Picker.Selected := First_Row (UI, Height - Chrome) + Item.Node - 3;
         UI.Name := Null_Unbounded_String;
         if Activate then
            Dispatch ((Key => K.Enter, others => <>));
         end if;
      end if;
   elsif Activate and Item.Node > Button_Count + 1 and Show_Tabs (UI) then
      declare
         L : constant Strip_Layout := Strip_At (Model.Status, UI, Width);
         X : constant Natural := Visible (Item.Node).X;
      begin
         if Item.Node = Visible.Last_Index then
            Send (New_Tab);
         else
            if Tab_At (L, X) = 0 then
               UI.First_Tab := L.First + (if X = 0 then -1 else 1);
            else
               Send ((if Tab_Close (L, X) then Close_Tab else Select_Tab), Target => Videolib.Tick (Tab_At (L, X)));
            end if;
         end if;
      end;
   elsif Item.Node in 1 .. Button_Count then
      UI.Keyboard := True;
      UI.Focus := Button'Val (Item.Node - 1);
      if Activate then
         Dispatch ((Key => K.Enter, others => <>));
      end if;
   end if;
end Accessible_Action;
