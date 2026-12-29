with Ada.Command_Line;
with Ada.Streams; use Ada.Streams;
with GNAT.OS_Lib; use GNAT.OS_Lib;

--  Deterministic test data only. Uncompressed BGR and silent PCM in a
--  fixed AVI layout. Exactly 320 mono samples per 25 Hz video frame.
procedure Soak_Fixture is
   Short : constant Boolean := Ada.Command_Line.Argument_Count = 1 and then Ada.Command_Line.Argument (1) = "--short";
   Count : constant Positive := (if Short then 75 else 45_000);
   Path : constant String := (if Short then "obj/short.avi" else "obj/soak.avi");
   Pixels : constant := 32 * 24 * 3;
   Samples : constant := 320 * 2;
   Pair_Size : constant := Pixels + Samples + 16;
   Data : Stream_Element_Array (1 .. 64 * 1024);
   Last : Stream_Element_Offset := 0;
   File : File_Descriptor := Invalid_FD;
   Closed : Boolean;

   procedure Flush is
   begin
      if Write (File, Data (1)'Address, Integer (Last)) /= Integer (Last) then
         raise Program_Error with "incomplete fixture write";
      end if;
      Last := 0;
   end Flush;

   procedure Number (Value : Natural; Width : Positive := 4) is
      Rest : Natural := Value;
   begin
      for I in 1 .. Width loop
         Last := Last + 1;
         Data (Last) := Stream_Element (Rest mod 256);
         Rest := Rest / 256;
      end loop;
      pragma Assert (Rest = 0);
   end Number;

   procedure Tag (Value : String) is
   begin
      for C of Value loop
         Number (Character'Pos (C), 1);
      end loop;
   end Tag;

   procedure Fill (Size : Positive; Value : Stream_Element := 0) is
      Stop : constant Stream_Element_Offset := Last + Stream_Element_Offset (Size);
   begin
      Data (Last + 1 .. Stop) := [others => Value];
      Last := Stop;
   end Fill;

   procedure Track (Video : Boolean) is
   begin
      Tag ("LIST");
      Number (if Video then 116 else 92);
      Tag ("strlstrh");
      Number (56);
      if Video then
         Tag ("vidsDIB ");
      else
         Tag ("auds");
         Fill (4);
      end if;
      Fill (12);
      Number (if Video then 1 else 2);
      Number (if Video then 25 else 16_000);
      Number (0);
      Number (if Video then Count else Count * 320);
      Number (if Video then Pixels else Samples);
      Fill (4, 255);
      Number (if Video then 0 else 2);
      Fill (4);
      Number ((if Video then 32 else 0), 2);
      Number ((if Video then 24 else 0), 2);
      Tag ("strf");
      if Video then
         Number (40);
         Number (40);
         Number (32);
         Number (24);
         Number (1, 2);
         Number (24, 2);
         Number (0);
         Number (Pixels);
         Fill (16);
      else
         Number (16);
         Number (1, 2);
         Number (1, 2);
         Number (8_000);
         Number (16_000);
         Number (2, 2);
         Number (16, 2);
      end if;
   end Track;
begin
   if not Short and Ada.Command_Line.Argument_Count /= 0 then
      raise Constraint_Error with "soak_fixture [--short]";
   end if;
   File := Create_New_File (Path, Binary);
   if File = Invalid_FD then
      raise Program_Error with "need a fresh fixture path";
   end if;
   Tag ("RIFF");
   Number (316 + Count * Pair_Size);
   Tag ("AVI LIST");
   Number (292);
   Tag ("hdrlavih");
   Number (56);
   Number (40_000);
   Number (25 * Pair_Size);
   Fill (8);
   Number (Count);
   Number (0);
   Number (2);
   Number (Pixels);
   Number (32);
   Number (24);
   Fill (16);
   Track (True);
   Track (False);
   Tag ("LIST");
   Number (4 + Count * Pair_Size);
   Tag ("movi");
   pragma Assert (Last = 324);
   for I in 1 .. Count loop
      if Last + Pair_Size > Data'Last then
         Flush;
      end if;
      Tag ("00db");
      Number (Pixels);
      Fill (Pixels, Stream_Element ((I / 25) mod 128 + 64));
      Tag ("01wb");
      Number (Samples);
      Fill (Samples);
   end loop;
   Flush;
   Close (File, Closed);
   File := Invalid_FD;
   if not Closed then
      raise Program_Error with "fixture close failed";
   end if;
exception
   when others =>  --  AQ: audited exception boundary, close the output and propagate
      if File /= Invalid_FD then
         Close (File);
      end if;
      raise;
end Soak_Fixture;
