with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO;
with Movies.GUI; use Movies.GUI;

--  Run after soak_fixture with the same argument. Redirect stdout to retain frame timing data.
procedure Window_Probe is
   Result : Outcome;
begin
   if Argument_Count = 0 then
      Result := Measure ("obj/soak.avi", 45_000);
   elsif Argument_Count = 1 and then Argument (1) = "--short" then
      Result := Measure ("obj/short.avi", 75);
   else
      raise Constraint_Error with "window_probe [--short]";
   end if;
   Ada.Text_IO.Put_Line (Result'Image);
   Set_Exit_Status (case Result is when Pass => Success, when Fail => Failure, when Skip => 77);
end Window_Probe;
