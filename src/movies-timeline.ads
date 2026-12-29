--  Arithmetic independent of the window, file system and media engine.
package Movies.Timeline with SPARK_Mode is
   --  Nonnegative interval or absolute timestamp.
   subtype Nanoseconds is Long_Long_Integer range 0 .. Long_Long_Integer'Last;
   --  Interpolate a seek time without overflowing.
   --  @param Length Known duration in nanoseconds.
   --  @param X Nonnegative track coordinate.
   --  @param Width Rightmost coordinate.
   --  @return Interpolated position, rounded down.
   function Scale (Length : Nanoseconds; X : Natural; Width : Positive) return Nanoseconds
     with Pre => X <= Width,
          Post => Scale'Result <= Length and then (if X = Width then Scale'Result = Length);
   --  Apply a signed offset with saturation.
   --  @param Position Current playback time.
   --  @param Offset Signed seek distance in nanoseconds.
   --  @param Last End of stream or maximum representable time.
   --  @return Target clamped to the available interval.
   function Shift (Position : Nanoseconds; Offset : Long_Long_Integer; Last : Nanoseconds) return Nanoseconds
     with Pre => Position <= Last, Post => Shift'Result <= Last;
end Movies.Timeline;
