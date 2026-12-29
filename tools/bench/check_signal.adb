with Ada.Command_Line;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;
with Videolib_Fixtures.Audio_Interop;

--  Check only a private 48 kHz stereo s16le monitor capture of mkv_raw_pcm_s16le.mkv.
--  Allow zero padding around the clip. No gap or duplicate inside the signal is valid.
procedure Check_Signal is
   use Ada.Streams;
   package IO renames Ada.Streams.Stream_IO;
   Source : IO.File_Type;
   Data : Stream_Element_Array (1 .. 4_096);
   Last : Stream_Element_Offset;
   Expected : constant Positive := 9_600 * 2;
   Count : Natural := 0;
   Left : Boolean := True;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      raise Constraint_Error with "check_signal PRIVATE_MONITOR.raw";
   end if;
   IO.Open (Source, IO.In_File, Ada.Command_Line.Argument (1));
   while not IO.End_Of_File (Source) loop
      IO.Read (Source, Data, Last);
      if Last mod 4 /= 0 then
         raise Program_Error with "partial stereo frame";
      end if;
      for I in 1 .. Last / 2 loop
         declare
            Word : constant Natural := Natural (Data (2 * I - 1)) + 256 * Natural (Data (2 * I));
            Value : constant Integer := (if Word >= 32_768 then Word - 65_536 else Word);
         begin
            if Count in 1 .. Expected - 1 or else Value /= 0 then
               if Count >= Expected or else Left /= (Count mod 2 = 0) or else
                 Value /= Videolib_Fixtures.Audio_Interop.Signal (1 + Count mod 2, Count / 2)
               then
                  raise Program_Error with "unexpected sample at" & Count'Image;
               end if;
               Count := Count + 1;
            end if;
            Left := not Left;
         end;
      end loop;
   end loop;
   IO.Close (Source);
   if Count /= Expected then
      raise Program_Error with "missing samples, observed" & Count'Image;
   end if;
   Ada.Text_IO.Put_Line ("PASS" & Count'Image & " contiguous samples");
end Check_Signal;
