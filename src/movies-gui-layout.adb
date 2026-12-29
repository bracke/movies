separate (Movies.GUI)
function Layout (P : Popup_State; Width, Height : Positive) return Popup_Layout is
   Palette_Open : constant Boolean := P.Kind = Palette;
   Header : constant Natural := (if Palette_Open then 40 else 6);
   W : constant Positive := Integer'Min (Width - 12, (if Palette_Open then 540 else 364));
   Count : constant Natural := P.Items.Last_Index;
   Visible : constant Natural := Integer'Min (Count, (Height - Header - 18) / 28);
   H : constant Positive := Header + 6 + 28 * Integer'Max (1, Visible);
   First : constant Positive := Integer'Max
     (1, Integer'Min (Integer'Max (P.Index - Visible + 1, Integer'Min (P.First, P.Index)), Count - Visible + 1));
begin
   return
     (X => (if Palette_Open then (Width - W) / 2 else Integer'Min (Width - W - 6, P.Anchor_X)),
      Y => (if Palette_Open then (Height - H) / 3 else Integer'Min (Height - H - 6, P.Anchor_Y)),
      W => W, H => H, Header => Header, First => First, Last => First + Visible - 1);
end Layout;
