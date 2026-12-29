package body Movies.Timeline with SPARK_Mode is
   function Scale (Length : Nanoseconds; X : Natural; Width : Positive) return Nanoseconds is
      W : constant Nanoseconds := Nanoseconds (Width);
      P : constant Nanoseconds := Nanoseconds (X);
      Q : constant Nanoseconds := Length / W;
      R : constant Nanoseconds := Length rem W;
   begin
      pragma Assert (Q * W + R = Length);
      pragma Assert (Q * P <= Q * W);
      pragma Assert (R * P <= R * W);
      pragma Assert (R * P / W <= R);
      return Q * P + R * P / W;
   end Scale;

   function Shift (Position : Nanoseconds; Offset : Long_Long_Integer; Last : Nanoseconds) return Nanoseconds is
     (if Offset > Last - Position then Last elsif Offset < -Position then 0 else Position + Offset);
end Movies.Timeline;
