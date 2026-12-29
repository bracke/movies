separate (Movies_Tests)
procedure Switch_Video (T : in out Context) is
   pragma Unreferenced (T);
   use Videolib_Fixtures.Matroska;
   use Videolib_Fixtures.Matroska_Set;
   use type Hostkit.Fs.Delete_Tree_Outcome, Guikit.Shared_Bytes.Bytes, Movies.Settings.Language, Videolib.Track_Id;
   package IO renames Ada.Streams.Stream_IO;
   Folder : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-switch");
   Clip : constant String := Hostkit.Fs.Join (Folder, "tracks.mkv");
   function Video (Number : U64; Lang : String; Codec : String := "V_UNCOMPRESSED")
                   return Videolib_Fixtures.Builder is
     (Element (Track_Entry_Id,
       UInt (Track_Number_Id, Number) & UInt (Track_UID_Id, Number) & UInt (Track_Type_Id, 1) &
       Str (Language_Id, Lang) & Str (Codec_Id_Id, Codec) &
       Element (Video_Id, UInt (Pixel_Width_Id, Raw_Width) & UInt (Pixel_Height_Id, Raw_Height) &
                Bin (Colour_Space_Id, [73, 52, 50, 48]))));
   Data : Videolib_Fixtures.Builder := UInt (Timestamp_Id, 0);
   File : IO.File_Type;
   Bus : aliased Channel;
   Worker : Controller (Bus'Access, null, False);
   OK : Boolean;
   Before, Switched : View;
   procedure Send (Kind : Action; Value : Videolib.Tick := 0) is
   begin
      Bus.Send ((Kind, Value, To_Unbounded_String (Clip), False, Bus.Current.Status.Id, others => <>), OK);
      Assert (OK, Kind'Image);
   end Send;
   procedure Await_State (State : Phase; Generation : Identity) is
   begin
      for I in 1 .. 500 loop
         declare
            S : constant Snapshot := Bus.Current.Status;
         begin
            Assert (S.Error = Videolib.Ok, "dual video " & S.Error'Image);
            if S.State = State and S.Id.Generation = Generation and S.Has_Frame then
               return;
            end if;
         end;
         delay 0.002;
      end loop;
      Assert (False, "dual video " & State'Image & Bus.Current.Status.Id.Generation'Image);
   end Await_State;
begin
   for I in 0 .. 24 loop
      declare
         Stamp_Ms : constant Natural := 100 * (I / 2) + 35 * (I mod 2);
      begin
         Data := Data & Simple (1, Stamp_Ms, Raw_Picture (I)) & Simple (2, Stamp_Ms, Raw_Picture (50 + I));
      end;
   end loop;
   IO.Create (File, IO.Out_File, Clip);
   IO.Write (File, Videolib_Fixtures.To_Array
     (Wrap ("matroska", Basic_Info & Element (Tracks_Id, Video (1, "dan") & Video (2, "eng") &
            Video (3, "deu", "V_UNSUPPORTED")) &
            Element (Cluster_Id, Data))));
   IO.Close (File);
   Send (Open_Files);
   Await_State (Playing, 0);
   Send (Pause);
   Await_State (Paused, 1);
   Send (Seek_To, 36_000_000);
   Await_State (Paused, 2);
   Before := Bus.Current;
   Assert (Index (Before.Status.Details, "UNSUPPORTED_CODEC") > 0, "inactive codec classification");
   Assert (Before.Status.Video.Count = 2 and Before.Status.Video.Current = 1 and
           Before.Status.Position.Value = 100_000_000, "VFR landing");
   Send (Next_Video, 2);
   Await_State (Paused, 3);
   Switched := Bus.Current;
   Assert (Switched.Status.Video.Current = 2 and Switched.Status.Video.Tracks (2) = 2 and
           Switched.Status.Video.Languages (2) = Movies.Settings.English, "selected stream metadata");
   Assert (Switched.Status.Position.Value = Before.Status.Position.Value and
           Switched.Frame.Pixels /= Before.Frame.Pixels, "new track at same timestamp");
   Send (Next_Video);
   Await_State (Paused, 4);
   Assert (Bus.Current.Frame.Pixels = Before.Frame.Pixels, "original track restored");
   Send (Step_Forward);
   Await_State (Paused, 5);
   Assert (Bus.Current.Status.Position.Value = 135_000_000, "VFR next");
   Send (Step_Backward);
   Await_State (Paused, 6);
   Assert (Bus.Current.Frame.Pixels = Before.Frame.Pixels, "VFR previous");
   Send (Quit);
   while not Worker'Terminated loop
      delay 0.002;
   end loop;
   Assert (Hostkit.Fs.Delete_Tree_No_Follow (Folder) = Hostkit.Fs.Tree_Deleted, "cleanup");
exception
   when others =>  --  AQ: audited exception boundary, stop the worker before propagating
      Bus.Send ((Kind => Quit, others => <>), OK);
      raise;
end Switch_Video;
