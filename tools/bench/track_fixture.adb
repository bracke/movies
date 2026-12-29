with GNAT.OS_Lib; use GNAT.OS_Lib;
with Videolib_Fixtures; use Videolib_Fixtures;
with Videolib_Fixtures.Matroska; use Videolib_Fixtures.Matroska;
with Videolib_Fixtures.Matroska_Set; use Videolib_Fixtures.Matroska_Set;

--  Synthetic Matroska with two independent mono outputs and two timed text tracks.
procedure Track_Fixture is
   Info : constant Builder := Element (Info_Id, UInt (Scale_Id, 1_000_000) & Float_64 (Duration_Id, 4_000.0));
   function Track (Id, Kind : U64; Codec, Language : String; Extra : Builder := (others => <>)) return Builder is
     (Element (Track_Entry_Id, UInt (Track_Number_Id, Id) & UInt (Track_UID_Id, Id) & UInt (Track_Type_Id, Kind)
               & Str (Codec_Id_Id, Codec) & Str (Language_Id, Language) & Extra));
   function Audio (Id : U64; Language : String; Rate : Natural) return Builder is
     (Track (Id, 2, "A_PCM/INT/LIT", Language, UInt (Default_Duration_Id, 40_000_000)
             & Element (Audio_Id, Float_64 (Sampling_Id, Long_Float (Rate)) & UInt (Channels_Id, 1)
                        & UInt (Bit_Depth_Id, 16))));
   Tracks : constant Builder := Element (Tracks_Id,
     Track (1, 1, "V_UNCOMPRESSED", "und", UInt (Default_Duration_Id, 40_000_000) &
       Element (Video_Id, UInt (Pixel_Width_Id, 160) & UInt (Pixel_Height_Id, 90)
                & Bin (Colour_Space_Id, [73, 52, 50, 48]))) &
     Audio (2, "dan", 8_000) & Audio (3, "eng", 16_000) &
     Track (4, 17, "S_TEXT/UTF8", "dan") & Track (5, 17, "S_TEXT/UTF8", "deu"));
   Cluster : Builder := UInt (Timestamp_Id, 0);
   Output : File_Descriptor := Invalid_FD;
   Closed : Boolean;
begin
   for I in 0 .. 99 loop
      declare
         Picture : Builder;
      begin
         Picture.Bytes ([1 .. 7_200 => Byte (40 + I)]);
         Picture.Bytes ([1 .. 7_200 => 220]);
         Picture.Bytes ([1 .. 7_200 => 128]);
         Cluster.Append (Simple (1, I * 40, Picture));
         Cluster.Append (Simple (2, I * 40, From (Byte_Array'[1 .. 640 => 0])));
         Cluster.Append (Simple (3, I * 40, From (Byte_Array'[1 .. 1_280 => 0])));
         if I = 0 then
            Cluster.Append (Group (4, 0, From ("Blå himmel"), Duration => 2_000));
            Cluster.Append (Group (5, 0, From ("Grüße שלום"), Duration => 2_000));
         end if;
      end;
   end loop;
   declare
      Data : constant Byte_Array := To_Array (Wrap ("matroska", Info & Tracks & Element (Cluster_Id, Cluster)));
   begin
      Output := Create_New_File ("obj/multitrack.mkv", Binary);
      if Output = Invalid_FD or else Write (Output, Data'Address, Data'Length) /= Data'Length then
         raise Program_Error with "could not create obj/multitrack.mkv";
      end if;
      Close (Output, Closed);
      Output := Invalid_FD;
      if not Closed then
         raise Program_Error with "close failed";
      end if;
   end;
exception
   when others =>  --  AQ: audited exception boundary, close the output and propagate
      if Output /= Invalid_FD then
         Close (Output);
      end if;
      raise;
end Track_Fixture;
