separate (Movies.GUI.Session)
function Tab_Input (E : Event) return Boolean is
   S : Snapshot renames Model.Status;
   L : constant Strip_Layout := Strip_At (S, UI, Width);
   X, Y : Glfw.Size;
   A, B : Integer;
   I : Natural;
   procedure Scroll (Back : Boolean) is
   begin
      if Back and L.First > 1 then
         UI.First_Tab := L.First - 1;
      elsif not Back and L.Last < S.Tabs.Count then
         UI.First_Tab := L.First + 1;
      end if;
      UI.Hover_Tab := 0;
   end Scroll;
begin
   if E.Key = K.Escape and UI.Press_Tab > 0 then
      UI.Press_Tab := 0;
      UI.Drag_Tab := 0;
      return True;
   elsif not Show_Tabs (UI) or not (E.Motion or E.Click or E.Wheel /= 0) then
      return E.Middle_Click;
   end if;
   if Headless then
      A := Integer (E.X);
      B := Integer (E.Y);
   else
      Win.Get_Size (X, Y);
      if X = 0 or Y = 0 then
         return True;
      end if;
      A := Integer (E.X * Float (Width) / Float (X));
      B := Integer (E.Y * Float (Height) / Float (Y));
   end if;
   I := (if B in 34 .. 33 + Tab_Height then Tab_At (L, A) else 0);
   if E.Motion then
      if Win /= null and UI.Hover_Tab /= I then
         Win.Dirty := True;
      end if;
      UI.Hover_Tab := I;
   end if;
   if UI.Press_Tab > 0 and (abs (A - UI.Press_X) > 5 or abs (B - UI.Press_Y) > 5) then
      UI.Drag_Tab := UI.Press_Tab;
   end if;
   if E.Click and not E.Pressed and UI.Drag_Tab > 0 then
      if I /= 0 then
         Send (Reorder_Tab, Target => Videolib.Tick (I), Origin => UI.Drag_Tab);
      elsif B not in 34 .. 33 + Tab_Height or A not in 0 .. Width - 1 then
         Detach (UI.Drag_Tab, True);
      end if;
      UI.Press_Tab := 0;
      UI.Drag_Tab := 0;
      return True;
   elsif E.Click and not E.Pressed then
      UI.Press_Tab := 0;
   end if;
   if B not in 34 .. 33 + Tab_Height or E.Right_Click then
      return E.Middle_Click;
   elsif E.Wheel /= 0 then
      Scroll (E.Wheel < 0);
   elsif E.Middle_Click then
      if I /= 0 then
         Send (Close_Tab, Target => Videolib.Tick (I));
      end if;
   elsif E.Motion then
      UI.Hover := Scrubber;
      if UI.Drag_Tab > 0 and L.Left > 0 and (A < L.Left or A >= Width - L.Left) then
         Scroll (A < L.Left);
      end if;
   elsif E.Pressed then
      if I /= 0 and not Tab_Close (L, A) then
         UI.Press_Tab := I;
         UI.Press_X := A;
         UI.Press_Y := B;
      end if;
   elsif I /= 0 then
      Send ((if Tab_Close (L, A) then Close_Tab else Select_Tab), Target => Videolib.Tick (I));
   elsif A in L.Plus .. L.Plus + 31 then
      Send (New_Tab);
   elsif L.Left > 0 then
      Scroll (A < L.Left);
   end if;
   return True;
end Tab_Input;
