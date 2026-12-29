separate (Movies.GUI)
function Layout (P : Popup_State; Width, Height : Positive) return Popup_Layout is
   Count : constant Natural := P.Items.Last_Index;
   W : constant Positive := Integer'Min (Width - 12, 364);
   Visible : constant Natural := Integer'Min (Count, (Height - 24) / 28);
   H : constant Positive := 12 + 28 * Integer'Max (1, Visible);
   function First (Rows : Natural) return Positive is
     (1 + Guikit.Layout.Scroll_Offset_For_Selection (P.Index, Count, Positive'Max (1, Rows), P.First - 1));
begin
   if P.Kind = Palette then
      declare
         A : constant Positive := Width * 8 / 10;
         B : constant Positive := Height * 8 / 10;
         R : constant Guikit.Layout.Palette_Layout := Guikit.Layout.Calculate_Palette_Layout
           ((Width - A) / 2, Natural'Min (Line_Size, Height - B), A, B,
            Line_Size, Guikit.Layout.Palette_Title_Height (Line_Size));
         Rows : constant Natural := Natural'Min
           (Count, Guikit.Layout.Visible_Row_Count (R.Results_Height, R.Row_Height));
      begin
         return (X => R.X, Y => R.Y, W => A, H => B, Header => R.Results_Y - R.Y,
                 Row_Size => R.Row_Height, Rows_X => R.Results_X, Rows_Width => R.Results_Width,
                 First => First (Rows), Last => First (Rows) + Rows - 1);
      end;
   end if;
   return (X => Integer'Min (Width - W - 6, P.Anchor_X), Y => Integer'Min (Height - H - 6, P.Anchor_Y),
           W => W, H => H, Header => 6, First => First (Visible), Last => First (Visible) + Visible - 1,
           others => <>);
end Layout;
