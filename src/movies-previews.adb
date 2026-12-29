with Imagelib;
with Movies.History;
with Videolib.Rendering;
with Videolib.Thumbnails;

package body Movies.Previews is
   use Ada.Strings.Unbounded;
   package V renames Videolib;
   use type V.Status_Code;
   protected body Mailbox is
      procedure Request (Item : Job) is
      begin
         if Stopped then
            return;
         end if;
         Cancel;
         Latest := Item;
         Latest.Token := V.Limits.New_Token;
         Pending := True;
      end Request;

      procedure Cancel (Closing : Boolean := False) is
      begin
         V.Limits.Cancel (Latest.Token);
         Stopped := Stopped or Closing;
         Pending := False;
         Shown := (others => <>);
      end Cancel;

      entry Take (Item : out Job; Done : out Boolean) when Pending or Stopped is
      begin
         Item := Latest;
         Pending := False;
         Done := Stopped;
      end Take;

      procedure Publish (Item : Job; Value : Result) is
      begin
         if not Stopped and then not V.Limits.Is_Cancelled (Item.Token) then
            Shown := Value;
         end if;
      end Publish;

      function Current return Result is (Shown);
   end Mailbox;

   task body Worker is
      use type Commands.Stamp, V.Track_Id, V.Tick, V.Byte_Count;
      Bounds : constant V.Limits.Limit_Set :=
        (Media.Bounds with delta Max_Session_Memory => 128 * 1024 * 1024, Max_Workers => 1,
         Max_Output_Queue_Frames => 1, Max_Seek_Scan_Bytes => 32 * 1024 * 1024, Max_Seek_Scan_Packets => 2_048);
      --  All entries share one source and display configuration. Even at
      --  full size the ring holds at most 32 * 256 * 144 * 4 bytes.
      type Slot is record
         Target : V.Tick := 0;
         Thumbnail : Result;
      end record;
      Cache : array (1 .. 32) of Slot;
      Context, Item : Job;
      Next : Positive := Cache'First;
      Done : Boolean;
      Image : Imagelib.Image;
      Report : V.Thumbnails.Thumbnail_Report;
      Value : Result;
      function Matches return Boolean is
        (Length (Item.Revision) = 0 or else History.Revision (To_String (Item.Path)) = Item.Revision);
      procedure Lookup is
         Portrait : constant Boolean := Item.Turns mod 2 = 1;
      begin
         if Context.Frame_Mib /= Item.Frame_Mib or else Context.Id /= Item.Id
           or else Context.Video /= Item.Video or else Context.Turns /= Item.Turns
           or else Context.Path /= Item.Path or else Context.Revision /= Item.Revision
         then
            Cache := [others => <>];
            Context := Item;
            Next := Cache'First;
         end if;
         if not Media.Regular (To_String (Item.Path)) or else not Matches then
            return;
         end if;
         for Entry_Data of Cache loop
            if Entry_Data.Target = Item.Target and then Entry_Data.Thumbnail.Status = V.Ok then
               Value := Entry_Data.Thumbnail;
               return;
            end if;
         end loop;
         V.Thumbnails.Extract_File
           (To_String (Item.Path),
            (Policy => V.Thumbnails.At_Time, Time => Item.Target,
             Render => (Mode => V.Rendering.Fit_Within, Width => (if Portrait then 144 else 256),
                        Height => (if Portrait then 256 else 144), others => <>),
             others => <>), Image, Report, Value.Status,
            (Bounds with delta Max_Frame_Pixels => V.Positive_64 (Item.Frame_Mib * 1_048_576)), Item.Token, Item.Video);
         if Value.Status = V.Ok and then not Matches then
            Value.Status := V.Unreadable;
         elsif Value.Status = V.Ok and then not V.Limits.Is_Cancelled (Item.Token) then
            Value.Frame := Media.Share (Image, Item.Turns);
            Value.Actual := Report.Actual;
            if Length (Item.Revision) > 0 then
               Cache (Next) := (Item.Target, Value);
               Next := Next mod Cache'Length + 1;
            end if;
         end if;
      end Lookup;
   begin
      loop
         Bus.Take (Item, Done);
         exit when Done;
         Value := (Id => Item.Id, Status => V.Unreadable, others => <>);
         Lookup;
         Bus.Publish (Item, Value);
      end loop;
   end Worker;
end Movies.Previews;
