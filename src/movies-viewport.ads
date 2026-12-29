--  @summary
--  Aspect-preserving placement of video frames.

package Movies.Viewport with Pure is
   --  Compute an integer destination after orientation and pixel aspect correction.
   --  The caller clips the rectangle to the drawable area. Scaling can put its origin outside the area.
   --  A zero width or height produces an empty rectangle without allocating image storage.

   --  Maximum supported image dimension in pixels.
   subtype Source_Size is Positive range 1 .. 8_192;
   --  Drawable area dimension including minimized windows.
   subtype Extent is Natural range 0 .. 16_384;
   --  Fit, integral scale or cropped fill.
   subtype Mode is Natural range 0 .. 5;
   --  Destination before clipping.
   --  @field X Horizontal offset.
   --  @field Y Vertical offset.
   --  @field Width Scaled pixel width.
   --  @field Height Scaled pixel height.
   type Rectangle is record
      X, Y : Integer := 0;
      Width, Height : Natural := 0;
   end record;
   --  Compute aspect preserving placement.
   --  @param Source_Width Display pixels across after rotation.
   --  @param Source_Height Display pixels down after rotation.
   --  @param Width Available area in pixels.
   --  @param Height Available area in pixels.
   --  @param Zoom Zero fits, one through four scale by an integer, five fills.
   --  @return Centered destination relative to the clip area, empty for an absent surface.
   function Place (Source_Width, Source_Height : Source_Size; Width, Height : Extent; Zoom : Mode) return Rectangle;
end Movies.Viewport;
