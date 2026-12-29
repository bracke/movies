with Ada.Text_IO;
with Movies.Timeline; use Movies.Timeline;

--  Runs from a clean checkout without the playback or graphics dependencies.
procedure Timeline_Probe is
   Last : constant Nanoseconds := Nanoseconds'Last;
   Lengths : constant array (Positive range <>) of Nanoseconds :=
     [0, 1, 999, 7_200_000_000_000, Last - 1, Last];
   Checks : Natural := 0;
begin
   for Length of Lengths loop
      for Width in 1 .. 128 loop
         for X in 0 .. Width loop
            declare
               Expected : constant Long_Long_Long_Integer :=
                 Long_Long_Long_Integer (Length) * Long_Long_Long_Integer (X) / Long_Long_Long_Integer (Width);
            begin
               if Scale (Length, X, Width) /= Nanoseconds (Expected) then
                  raise Program_Error with "incorrect seek position";
               end if;
               Checks := Checks + 1;
            end;
         end loop;
      end loop;
      if Shift (Length, Long_Long_Integer'First, Last) /= 0 or else Shift (Length, Last, Last) /= Last
        or else Shift (Length, -Length, Length) /= 0 or else Shift (Length, 0, Length) /= Length
      then
         raise Program_Error with "incorrect seek saturation";
      end if;
   end loop;
   Ada.Text_IO.Put_Line ("PASS" & Checks'Image & " seek positions and extreme offsets");
end Timeline_Probe;
