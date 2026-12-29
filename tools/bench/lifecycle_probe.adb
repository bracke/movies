with Ada.Text_IO;
with GNAT.Directory_Operations;
with Movies.Media;
with Movies.Commands;
with Movies.Playback;
with Ada.Strings.Unbounded;
with Imagelib;
with Videolib.Limits;
with Videolib.Frames;
with Videolib.Players;
with Videolib.Seeking;
with Videolib.Timestamps;

--  Linux process resource regression. Exercise the same player repeatedly
--  and sample only after the caller has also released the last video frame.
procedure Lifecycle_Probe is
   package V renames Videolib;
   package D renames GNAT.Directory_Operations;
   use type V.Status_Code, V.Players.Player_State, V.Tick;
   Clip : constant String := "../videolib/tests/fixtures/generated/y4m_bars_420_32x24.y4m";
   Player : V.Players.Player;

   function Entries (Path : String) return Natural is
      Dir : D.Dir_Type;
      Name : String (1 .. 256);
      Last, Count : Natural := 0;
   begin
      D.Open (Dir, Path);
      loop
         D.Read (Dir, Name, Last);
         exit when Last = 0;
         if Name (1 .. Last) not in "." | ".." then
            Count := Count + 1;
         end if;
      end loop;
      D.Close (Dir);
      return Count;
   end Entries;

   procedure Cycle (Index : Natural) is
      Frame : V.Frames.Frame;
      Status : V.Status_Code;
      Position : V.Timestamps.Timestamp;
      Target : constant V.Tick := V.Tick (Index mod 10) * 40_000_000;
      procedure Check (Stage : String) is
      begin
         if Status /= V.Ok then
            raise Program_Error with Stage & Index'Image & " " & Status'Image;
         end if;
      end Check;
   begin
      Player.Play_File (Clip, Status, Sound => False, Bounds => Movies.Media.Bounds);
      Check ("open");
      Player.Apply (V.Players.Hold, Status);
      Check ("pause");
      Player.Apply (V.Players.Seek_Exact, Status, Position => Target);
      Check ("seek");
      Player.Current_Frame (Frame);
      Position := V.Seeking.Frame_Time (Frame);
      Player.Stop;
      if Frame.Is_Null or else not Position.Known or else Position.Value /= Target
        or else Player.State /= V.Players.Idle
      then
         raise Program_Error with "wrong frame or state at cycle" & Index'Image;
      end if;
   end Cycle;

   procedure Replacement is
      use Movies.Commands;
      use Movies.Playback;
      use Ada.Strings.Unbounded;
      Bus : aliased Channel;
      Worker : Controller (Bus'Access, null, False);
      Accepted : Boolean;
      Before : Stamp;
      procedure Post (Kind : Action; Path : String := "") is
      begin
         Bus.Send ((Kind, 0, To_Unbounded_String (Path), True, Bus.Current.Status.Id, others => <>), Accepted);
         if not Accepted then
            raise Program_Error with Kind'Image;
         end if;
      end Post;
      procedure Await_Status (State : Phase; Error : V.Status_Code := V.Ok) is
      begin
         for I in 1 .. 2_000 loop
            declare
               S : constant Snapshot := Bus.Current.Status;
            begin
               if S.State = State and then S.Error = Error then
                  return;
               end if;
            end;
            delay 0.001;
         end loop;
         raise Program_Error with "replacement timeout " & State'Image;
      end Await_Status;
   begin
      Post (Open_Files, Clip);
      Await_Status (Ready);
      Before := Bus.Current.Status.Id;
      Post (Open_Files, "alire.toml");
      Await_Status (Ready, V.Unknown_Format);
      if Bus.Current.Status.Id /= Before or not Bus.Current.Status.Has_Frame then
         raise Program_Error with "failed candidate replaced active frame";
      end if;
      declare
         Token : constant V.Limits.Cancellation_Token := Bus.Cancellation;
         Image : Imagelib.Image;
         S : Snapshot;
         Track : V.Track_Id;
      begin
         Post (Close_Media);
         Await_Status (Empty);
         Movies.Media.Prepare (Clip, S, Track, Image, Token);
         if S.Error /= V.Cancelled or S.Has_Frame then
            raise Program_Error with "cancelled open";
         end if;
      end;
      Post (Open_Files, Clip);
      Post (Quit);
   exception
      when others =>  --  AQ: audited exception boundary, stop the worker before propagating
         Bus.Send ((Kind => Quit, others => <>), Accepted);
         raise;
   end Replacement;

   Descriptors, Threads : Natural;
begin
   Cycle (0);
   Replacement;
   delay 0.020;
   Descriptors := Entries ("/proc/self/fd");
   Threads := Entries ("/proc/self/task");
   for I in 1 .. 1_000 loop
      Cycle (I);
      if I mod 50 = 0 then
         Replacement;
         for Attempt in 1 .. 50 loop
            exit when Entries ("/proc/self/task") = Threads;
            delay 0.002;
         end loop;
         if Entries ("/proc/self/fd") /= Descriptors or else Entries ("/proc/self/task") /= Threads then
            raise Program_Error with "retained descriptors or threads at cycle" & I'Image;
         end if;
      end if;
   end loop;
   Ada.Text_IO.Put_Line ("PASS 1000 cycles, descriptors" & Descriptors'Image & " threads" & Threads'Image);
end Lifecycle_Probe;
