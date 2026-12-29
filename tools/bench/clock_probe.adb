with Ada.Text_IO; use Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Videolib; use Videolib;
with Videolib.Frames;
with Videolib.Playback;
with Videolib.Seeking;
with Videolib.Timestamps;

--  In-memory minimal raw Y4M and variable-delay GIF fixtures. Each includes
--  the frame at exactly two hours so the last boundary is exercised too.
procedure Clock_Probe is
   package P renames Videolib.Playback;
   use type Byte_Offset;
   type Buffer is access Byte_Array;
   procedure Free is new Ada.Unchecked_Deallocation (Byte_Array, Buffer);
   Data : Buffer := new Byte_Array (1 .. 6_000_000);
   Last : Byte_Offset := 0;
   procedure Put_Bytes (Bytes : Byte_Array) is
   begin
      Data (Last + 1 .. Last + Bytes'Length) := Bytes;
      Last := Last + Bytes'Length;
   end Put_Bytes;

   procedure Header (Value : String) is
   begin
      for C of Value loop
         Last := Last + 1;
         Data (Last) := Character'Pos (C);
      end loop;
   end Header;

   procedure Check (Rate : Natural) is
      Clock : aliased P.Manual_Clock;
      Session : P.Session;
      Frame : Frames.Frame;
      Status : Status_Code;
      Count : constant Natural := 7200 * (if Rate = 0 then 25 else Rate);
      Intervals : constant array (0 .. 3) of Byte := [2, 3, 5, 6];
      Due : Tick := 0;
      Peak : Tick := 0;
      Name : constant String := (if Rate = 0 then "VFR" else Rate'Image & " fps");
   begin
      Last := 0;
      if Rate = 0 then
         Header ("GIF89a");
         Put_Bytes ([1, 0, 1, 0, 128, 0, 0, 0, 0, 0, 255, 255, 255]);
         for I in 0 .. Count loop
            Put_Bytes ([33, 249, 4, 0, Intervals (I mod 4), 0, 0, 0,
                        44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 68, 1, 0]);
         end loop;
         Put_Bytes ([1 => 59]);
      else
         Header ("YUV4MPEG2 W2 H2 F" & Rate'Image (2 .. 3) & ":1 Ip A1:1 C420" & ASCII.LF);
         for I in 0 .. Count loop
            Header ("FRAME" & ASCII.LF);
            Put_Bytes ([16, 16, 16, 16, 128, 128]);
         end loop;
      end if;
      P.Open_Memory (Session, Data (1 .. Last), Status, Time => Clock'Unchecked_Access);
      if Status /= Ok then
         raise Program_Error with Name & " open " & Status'Image;
      end if;
      P.Play (Session, Status);
      if Status /= Ok then
         raise Program_Error with Name & " play " & Status'Image;
      end if;
      for I in 0 .. Count loop
         if Rate /= 0 then
            Due := Tick (I) * 1_000_000_000 / Tick (Rate);
         end if;
         if Due > 0 then
            Clock.Set (Due - 1);
            P.Poll (Session, Frame, Status);
            if Status /= Would_Block then
               raise Program_Error with Name & " early" & I'Image & " " & Status'Image;
            end if;
         end if;
         Clock.Set (Due);
         P.Poll (Session, Frame, Status);
         if Status /= Ok then
            raise Program_Error with Name & " due" & I'Image & " " & Status'Image;
         end if;
         declare
            Seen : constant Timestamps.Timestamp := Seeking.Frame_Time (Frame);
         begin
            if not Seen.Known then
               raise Program_Error with "missing PTS";
            end if;
            Peak := Tick'Max (Peak, abs (Seen.Value - Due));
         end;
         if Rate = 0 and I < Count then
            Due := Due + Tick (Intervals (I mod 4)) * 10_000_000;
         end if;
      end loop;
      Put_Line (Name & " frames" & Natural'Image (Count + 1) & " last ns" & Due'Image & " peak error ns" & Peak'Image);
      if Due /= 7_200_000_000_000 or Peak /= 0 then
         raise Program_Error with "clock drift";
      end if;
   end Check;
begin
   Check (24);
   Check (30);
   Check (60);
   Check (0);
   Free (Data);
exception
   when others =>  --  AQ: audited exception boundary, free the fixture and propagate
      Free (Data);
      raise;
end Clock_Probe;
