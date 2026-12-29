with Hostkit.Durability;
with Hostkit.Metadata;
with Hostkit.Private_Paths;
with Imagelib.Encoding;

separate (Movies.Media)
function Save
  (Path : String; Image : Imagelib.Image;
   Confirmed : Unbounded_String := Null_Unbounded_String) return Status_Code
is
   use GNAT.OS_Lib;
   package FS renames Hostkit.Fs;
   package Meta renames Hostkit.Metadata;
   use type Meta.Entry_Identity, Meta.Entry_Revision;
   use type Hostkit.Private_Paths.Create_Outcome, Hostkit.Durability.Outcome;

   function Publish (Dir, Temp : String) return Boolean is
      Backup : constant String := FS.Join (Dir, "original.png");
      Parent : constant String := Ada.Directories.Containing_Directory (Path);
      Id : Meta.Entry_Identity;
      Before, Held : Meta.Entry_Revision;
      Claimed : Boolean := False;

      procedure Restore is
         Restored : Boolean;
         pragma Unreferenced (Restored);
      begin
         if Claimed then
            Restored := FS.Move_Exclusive (Backup, Path);
         end if;
      end Restore;
   begin
      if Length (Confirmed) > 0 then
         Id := Meta.Entry_Identity_Of (Path);
         Before := Meta.Entry_Revision_Of (Path);
         if History.Revision (Id, Before) /= Confirmed or else PNG_Revision (Path) /= Confirmed
           or else not FS.Move_Exclusive (Path, Backup)
         then
            return False;
         end if;
         Claimed := True;
         Held := Meta.Entry_Revision_Of (Backup);
         --  Rename can advance ctime. Check every other field on the actual entry moved.
         if Meta.Entry_Identity_Of (Backup) /= Id
           or else (Held with delta Changed_Seconds => Before.Changed_Seconds,
                    Changed_Nanoseconds => Before.Changed_Nanoseconds) /= Before
           or else Length (PNG_Revision (Backup)) = 0
           or else Hostkit.Durability.Sync_Directory (Dir) = Hostkit.Durability.Failed
         then
            Restore;
            return False;
         end if;
      end if;
      if not FS.Move_Exclusive (Temp, Path) then
         Restore;
         return False;
      end if;
      Claimed := False;
      if Hostkit.Durability.Sync_Directory (Parent) = Hostkit.Durability.Failed then
         return False;
      end if;
      return Length (Confirmed) = 0 or else
        (Meta.Entry_Identity_Of (Backup) = Id and then Meta.Entry_Revision_Of (Backup) = Held
         and then FS.Delete_File (Backup));
   exception
      when others =>
         --  AQ: Keep the old file recoverable even when a host call raises during publication.
         Restore;
         raise;
   end Publish;

   function Stage (Dir : String; Data : Imagelib.Byte_Array) return Status_Code is
      Temp : constant String := FS.Join (Dir, "new.png");
      File : constant File_Descriptor := Hostkit.Regular_Files.Create_New (Temp, 8#600#);
      Complete, Closed, Removed : Boolean;
      pragma Unreferenced (Removed);
   begin
      if File /= Invalid_FD then
         Complete := Write (File, Data (Data'First)'Address, Data'Length) = Data'Length
           and then Hostkit.Durability.Sync_Descriptor (Integer (File)) = Hostkit.Durability.Synced;
         Close (File, Closed);
         if Complete and then Closed and then Publish (Dir, Temp) then
            Removed := FS.Delete_Empty_Directory (Dir);
            return Ok;
         end if;
         Removed := FS.Delete_File (Temp);
      end if;
      --  A failed restore leaves original.png in place. Never recursively remove this directory.
      Removed := FS.Delete_Empty_Directory (Dir);
      return Io_Error;
   end Stage;
begin
   if not Movies.Local_Path (Path) or else Image.Width = 0 or else Image.Height = 0 then
      return Invalid_Argument;
   end if;
   declare
      Data : constant Imagelib.Byte_Array := Imagelib.Encoding.To_PNG (Image);
   begin
      if Data'Length = 0 then
         return Io_Error;
      end if;
      for I in 1 .. 9 loop
         declare
            Dir : constant String := Path & ".movies-save-" & Character'Val (Character'Pos ('0') + I);
         begin
            if Hostkit.Private_Paths.Create_Directory (Dir) = Hostkit.Private_Paths.Created then
               return Stage (Dir, Data);
            end if;
         end;
      end loop;
   end;
   return Io_Error;
end Save;
