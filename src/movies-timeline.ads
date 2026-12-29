--  @summary
--  Overflow-safe timeline arithmetic.

package Movies.Timeline with SPARK_Mode is
   --  Convert pixel positions and signed seek distances to nonnegative nanoseconds.
   --  Callers must supply coordinates and positions within the stated preconditions. Both operations
   --  are independent of player state, system clocks and devices.

   --  Nonnegative interval or absolute timestamp.
   subtype Nanoseconds is Long_Long_Integer range 0 .. Long_Long_Integer'Last;
   --  Interpolate a seek time without overflowing.
   --  @param Length Known duration in nanoseconds.
   --  @param X Nonnegative coordinate no greater than Width.
   --  @param Width Rightmost coordinate.
   --  @return Interpolated position, rounded down.
   --  @exception Assertion_Error X exceeds Width.
   function Scale (Length : Nanoseconds; X : Natural; Width : Positive) return Nanoseconds
     with Pre => X <= Width,
          Post => Scale'Result <= Length and then (if X = Width then Scale'Result = Length);
   --  Apply a signed offset with saturation.
   --  @param Position Current playback time, no greater than Last.
   --  @param Offset Signed seek distance in nanoseconds.
   --  @param Last End of stream or maximum representable time.
   --  @return Target clamped to the available interval.
   --  @exception Assertion_Error Position exceeds Last.
   function Shift (Position : Nanoseconds; Offset : Long_Long_Integer; Last : Nanoseconds) return Nanoseconds
     with Pre => Position <= Last, Post => Shift'Result <= Last;
end Movies.Timeline;
