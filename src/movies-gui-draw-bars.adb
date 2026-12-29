separate (Movies.GUI.Draw)
procedure Bars is
   package G renames Guikit.Glyph_Icons;
   procedure Button_Icon (B : Tile) is
      W : constant Positive := Cell (B, Width);
      A : constant Guikit.Layout.Toolbar_Button_Area := Guikit.Layout.Toolbar_Button_Area_Of
        (Left (B, Width), Baseline (B, Height), W, 30, 18,
         Group_Before => W >= 35 and B in Capture_Button | Slow | Softer | Caption,
         Group_After => W >= 35 and B in Queue_Button | Following | Fast | Louder);
      Enabled : constant Boolean := Available (B, S);
      Lit : constant Boolean := (B = Mute_Button and S.Muted) or (B = Caption and S.Captions)
        or (B = Full and UI.Fullscreen) or (B = Toggle and S.State = Playing);
      Hovered : constant Boolean := B = UI.Hover or (UI.Keyboard and B = UI.Focus);
      Bold : constant Boolean := Settings.Get (Prefs, Settings.Icon_Theme) = 1;
      Extra : constant Natural := Boolean'Pos (Bold);
      Ink : constant D.Render_Color := (if Enabled then D.Text_Color else D.Disabled_Text_Color);
      X : constant Natural := Left (B, Width) + (W - 16) / 2;
      Y : constant Natural := Baseline (B, Height) + 7;
      procedure Stroke (DX, DY, NW, NH : Natural) is
      begin
         Box (X + DX, Y + DY, NW + Extra, NH + Extra, Ink);
      end Stroke;
      procedure Arrow (Start : Natural; Reverse_Direction : Boolean; Size : Positive) is
      begin
         for J in 0 .. Size - 1 loop
            Stroke (Start + (if Reverse_Direction then J else Size - 1 - J), 7 - J, 1, 2 * J + 2);
         end loop;
      end Arrow;
      --  Video uses the dynamic layer. Rasterize toolkit glyphs into the same overlay as the buttons.
      procedure Glyph (Kind : G.Glyph_Kind) is
         T : D.Triangle_Command_Vectors.Vector;
         Size : constant Positive := Integer'Min (22, W - 2);
         Origin : constant Natural := Left (B, Width) + (W - Size) / 2;
         Top_Y : constant Natural := Baseline (B, Height) + (30 - Size) / 2;
      begin
         G.Draw (T, Size, Size, Kind, 0, 0, Size, Ink);
         for Tri of T loop
            for Row in 0 .. Size - 1 loop
               declare
                  PY : constant Float := Float (Row) + 0.5;
                  First : Float := Float (Size);
                  Last : Float := 0.0;
                  procedure Edge (X1, Y1, X2, Y2 : Float) is
                  begin
                     if (Y1 <= PY) /= (Y2 <= PY) then
                        declare
                           PX : constant Float := X1 + (PY - Y1) * (X2 - X1) / (Y2 - Y1);
                        begin
                           First := Float'Min (First, PX);
                           Last := Float'Max (Last, PX);
                        end;
                     end if;
                  end Edge;
               begin
                  Edge (Tri.X1, Tri.Y1, Tri.X2, Tri.Y2);
                  Edge (Tri.X2, Tri.Y2, Tri.X3, Tri.Y3);
                  Edge (Tri.X3, Tri.Y3, Tri.X1, Tri.Y1);
                  if Integer (Last) > Integer (First) then
                     Box (Origin + Integer (First), Top_Y + Row,
                          Integer (Last) - Integer (First) + Extra, 1 + Extra, Ink);
                  end if;
               end;
            end loop;
         end loop;
      end Glyph;
   begin
      Guikit.Widgets.Draw_Toolbar_Button
        (Boxes, Width, Height, A, Hovered, UI.Held and B = UI.Hover and Enabled, Lit);
      if Bold and Enabled and not (Hovered or Lit) then
         Box (Left (B, Width) + 2, Baseline (B, Height) + 2, W - 4, 26, D.Canvas_Color);
      end if;
      case B is
         when Open_Button => Glyph (G.Open);
         when Append_Button => Glyph (G.Create);
         when Capture_Button => Glyph (G.Save);
         when Queue_Button => Glyph (G.View_Details);
         when Full => Glyph (G.Full_Screen);
         when Details =>
            Stroke (7, 2, 2, 2); Stroke (5, 6, 4, 2); Stroke (7, 7, 2, 6); Stroke (5, 12, 6, 2);
         when Preferences =>
            for I in 0 .. 2 loop
               Stroke (1, 2 + 5 * I, 14, 1);
               Stroke (3 + 7 * (I mod 2), 1 + 5 * I, 3, 3);
            end loop;
         when Close_Button =>
            for I in 2 .. 13 loop
               Stroke (I, I, 2, 2); Stroke (15 - I, I, 2, 2);
            end loop;
         when Toggle =>
            if S.State = Playing then
               Stroke (3, 2, 4, 12); Stroke (10, 2, 4, 12);
            else
               Arrow (5, False, 8);
            end if;
         when Previous | Following =>
            Stroke ((if B = Previous then 2 else 12), 2, 2, 12);
            Arrow ((if B = Previous then 5 else 4), B = Previous, 7);
         when Skip_Back | Skip_Ahead =>
            Arrow (1, B = Skip_Back, 6); Arrow (8, B = Skip_Back, 6);
         when Halt => Stroke (2, 2, 12, 12);
         when Caption =>
            Stroke (0, 2, 16, 2); Stroke (0, 12, 16, 2);
            Stroke (0, 4, 2, 8); Stroke (14, 4, 2, 8);
            Stroke (3, 7, 10, 1); Stroke (3, 9, 4, 1); Stroke (8, 9, 5, 1);
         when Mute_Button =>
            Stroke (0, 5, 4, 6); Arrow (3, True, 6);
            if S.Muted then
               for I in 0 .. 4 loop
                  Stroke (10 + I, 5 + I, 2, 2); Stroke (14 - I, 5 + I, 2, 2);
               end loop;
            else
               Stroke (11, 5, 1, 6); Stroke (14, 3, 1, 10);
            end if;
         when Slow | Fast | Softer | Louder =>
            if B in Slow | Fast then
               Arrow (0, False, 7);
            else
               Stroke (0, 6, 2, 4); Stroke (3, 4, 2, 6); Stroke (6, 2, 2, 8);
            end if;
            Stroke (9, 7, 7, 2);
            if B in Fast | Louder then
               Stroke (12, 4, 2, 8);
            end if;
      end case;
   end Button_Icon;
begin
   for B in Tile loop
      Button_Icon (B);
   end loop;
end Bars;
