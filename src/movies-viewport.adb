package body Movies.Viewport is
   function Place (Source_Width, Source_Height : Source_Size; Width, Height : Extent; Zoom : Mode) return Rectangle is
      W, H : Positive;
      --  Round once, preserving at least one pixel on exceptionally thin images.
      function Scaled (Side, Fit, Other : Positive) return Positive is
        (Positive'Max (1, (Side * Fit + Other / 2) / Other));
   begin
      if Width = 0 or Height = 0 then
         return (others => <>);
      elsif Zoom in 1 .. 4 then
         W := Source_Width * Zoom;
         H := Source_Height * Zoom;
      elsif (Width * Source_Height <= Height * Source_Width) = (Zoom = 0) then
         W := Width;
         H := Scaled (Source_Height, Width, Source_Width);
      else
         W := Scaled (Source_Width, Height, Source_Height);
         H := Height;
      end if;
      return ((Width - W) / 2, (Height - H) / 2, W, H);
   end Place;
end Movies.Viewport;
