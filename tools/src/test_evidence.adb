with Ada.Strings.Fixed;
with Project_Tools.Text;

--  Require one successful result for every named registration and a complete
--  AUnit summary from the same run. Accept LF and CRLF from native runners.
function Test_Evidence (Suite, Log : String) return Boolean is
   use Ada.Strings.Fixed;
   function Occurrences (Source, Pattern : String) return Natural renames Project_Tools.Text.Count;
   Marker : constant String := "S.Add_Test (Caller.Create (""";
   Expected : constant Natural := Occurrences (Suite, Marker);
   Cursor : Natural := Suite'First;
   Start : Natural := Log'First;
   Results, Stage : Natural := 0;
begin
   if Expected = 0 or else Expected /= Occurrences (Suite, "S.Add_Test (Caller.Create") then
      return False;
   end if;
   while Start <= Log'Last loop
      declare
         Stop : Natural := Index (Log (Start .. Log'Last), "" & ASCII.LF);
      begin
         if Stop = 0 then
            Stop := Log'Last + 1;
         end if;
         declare
            Last : constant Natural := (if Stop > Start and then Log (Stop - 1) = ASCII.CR then Stop - 2 else Stop - 1);
            Line : constant String := Log (Start .. Last);
            procedure Check (Heading, Value : String; Number : Positive) is
            begin
               if Stage + 1 /= Number or else Trim (Line (Start + Heading'Length .. Last), Ada.Strings.Both) /= Value
               then
                  Stage := 99;
               else
                  Stage := Number;
               end if;
            end Check;
            Total : constant String := Trim (Expected'Image, Ada.Strings.Both);
         begin
            if Index (Line, "OK ") = Start then
               if Stage /= 0 or else Results >= Expected then
                  return False;
               end if;
               Cursor := Index (Suite (Cursor .. Suite'Last), Marker) + Marker'Length;
               declare
                  End_Name : constant Natural := Index (Suite (Cursor .. Suite'Last), """");
               begin
                  if End_Name <= Cursor or else Line /= "OK " & Suite (Cursor .. End_Name - 1) then
                     return False;
                  end if;
                  Cursor := End_Name + 1;
               end;
               Results := Results + 1;
            elsif Index (Line, "Total Tests Run:") = Start and then Results = Expected then
               Check ("Total Tests Run:", Total, 1);
            elsif Index (Line, "Successful Tests:") = Start then
               Check ("Successful Tests:", Total, 2);
            elsif Index (Line, "Failed Assertions:") = Start then
               Check ("Failed Assertions:", "0", 3);
            elsif Index (Line, "Unexpected Errors:") = Start then
               Check ("Unexpected Errors:", "0", 4);
            elsif Line = "[alr test] Test completed SUCCESSFULLY" and then Stage = 4 then
               Stage := 5;
            elsif Line /= "" and then (Results > 0 or else Stage > 0 or else Index (Line, "SKIP") = Start
                                        or else Index (Line, "Total Tests Run:") = Start) then
               return False;
            end if;
         end;
         Start := Stop + 1;
      end;
   end loop;
   return Stage = 5;
end Test_Evidence;
