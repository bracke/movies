with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Characters.Handling;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with GNAT.OS_Lib;
with Guikit.Utf8;
with Hostkit.Durability;
with Hostkit.Fs;
with Hostkit.Private_Paths;
with Hostkit.Regular_Files;
with Jsonlib.Documents;
with Jsonlib.Errors;
with Jsonlib.Parsers;
with Jsonlib.Serializers;
with Tomllib.Documents;
with Tomllib.Errors;
with Tomllib.Parsers;
with Ada.Calendar.Formatting;

package body Movies.History is
   package FS renames Hostkit.Fs;
   package OS renames GNAT.OS_Lib;
   use type OS.File_Descriptor, Hostkit.Durability.Outcome, Hostkit.Locks.Lock_Outcome;
   use type Videolib.Tick, Commands.Phase;
   Settings_File : constant String := "settings.toml";
   History_File : constant String := "history.json";

   function Directory return String is
      Base : constant String := FS.Config_Directory;
   begin
      return (if Base = "" then "" else FS.Join (Base, "movies"));
   end Directory;

   overriding procedure Finalize (Item : in out Store) is
   begin
      Hostkit.Locks.Release (Item.Guard);
   end Finalize;

   function Owns_History (Item : Store) return Boolean is (Length (Item.Root) > 0);

   function Enabled (Item : Store) return Boolean is (Item.Remember and Item.History_OK);

   function Revision (Path : String) return Name is
      Id : constant Hostkit.Metadata.Entry_Identity := Hostkit.Metadata.Entry_Identity_Of (Path);
      R : constant Hostkit.Metadata.Entry_Revision := Hostkit.Metadata.Entry_Revision_Of (Path);
   begin
      return Revision (Id, R);
   end Revision;

   function Revision (Id : Hostkit.Metadata.Entry_Identity; R : Hostkit.Metadata.Entry_Revision) return Name is
   begin
      if not Id.Available or not R.Available then
         return Null_Unbounded_String;
      end if;
      return To_Unbounded_String
        (Id.Volume'Image & Id.File_Number'Image & Id.Generation_High'Image & Id.Generation_Low'Image &
         R.Size'Image & R.Modified_Seconds'Image & R.Modified_Nanoseconds'Image &
         R.Changed_Seconds'Image & R.Changed_Nanoseconds'Image);
   end Revision;

   function Commit (Item : Store; File, Data : String) return Boolean is
      Root : constant String := To_String (Item.Root);
      Target : constant String := FS.Join (Root, File);
      FD : OS.File_Descriptor;
      Complete, Closed : Boolean;
   begin
      if not Hostkit.Locks.Is_Held (Item.Guard) or else FS.Is_Link (Target) then
         return False;
      end if;
      for I in 1 .. 16 loop
         declare
            Temp : constant String := Target & ".tmp" & I'Image;
         begin
            FD := Hostkit.Regular_Files.Create_New (Temp, 8#600#);
            if FD /= OS.Invalid_FD then
               Complete := OS.Write (FD, Data'Address, Data'Length) = Data'Length and then
                 Hostkit.Durability.Sync_Descriptor (Integer (FD)) = Hostkit.Durability.Synced;
               OS.Close (FD, Closed);
               if Complete and then Closed and then FS.Replace_File (Temp, Target) then
                  return Hostkit.Durability.Sync_Directory (Root) /= Hostkit.Durability.Failed;
               end if;
               Complete := FS.Delete_File (Temp);
               return False;
            end if;
         end;
      end loop;
      return False;
   end Commit;

   procedure Read (Path : String; Max : Positive; Data : out Name; OK : out Boolean) is
      Supported : Boolean;
      Buffer : String (1 .. 8_192);
      FD : OS.File_Descriptor;
      N : Integer;
   begin
      Data := Null_Unbounded_String;
      OK := False;
      if FS.Is_Link (Path) then
         return;
      elsif not Ada.Directories.Exists (Path) then
         OK := True;
         return;
      end if;
      FD := Hostkit.Regular_Files.Open_Read (Path, False, Supported);
      if FD = OS.Invalid_FD then
         return;
      end if;
      loop
         N := OS.Read (FD, Buffer'Address, Buffer'Length);
         exit when N <= 0 or else N > Max - Length (Data);
         Append (Data, Buffer (1 .. N));
      end loop;
      OS.Close (FD);
      OK := N = 0 and Length (Data) > 0;
   end Read;

   function File_Name (Kind : Tab_Document) return String is
     (case Kind is
         when Workspace => "tabs.v1", when Location => "window.v1",
         when Offer => "offer.v1");

   function Fetch (Folder : String; Kind : Tab_Document) return Name is
      Data : Name;
      OK : Boolean;
   begin
      if Folder = "" or else FS.Is_Link (Folder) then
         return Null_Unbounded_String;
      end if;
      if Kind = Location then
         declare
            Lock : constant String := FS.Join (Folder, "writer.lock");
            Probe : Hostkit.Locks.Lock;
         begin
            if not Ada.Directories.Exists (FS.Join (Folder, File_Name (Kind))) or else FS.Is_Link (Lock) or else
              Hostkit.Locks.Acquire (Lock, Hostkit.Locks.Lock_Shared, False, Probe) /= Hostkit.Locks.Lock_Busy
            then
               Hostkit.Locks.Release (Probe);
               return Null_Unbounded_String;
            end if;
         end;
      end if;
      Read (FS.Join (Folder, File_Name (Kind)), (if Kind = Location then 256 else 4_194_304), Data, OK);
      return (if OK then Data else Null_Unbounded_String);
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error => return Null_Unbounded_String;
   end Fetch;

   function Publish (Item : Store; Kind : Tab_Document; Data : Name) return Boolean is
   begin
      if not Owns_History (Item) or else Length (Data) > 4_194_304 then
         return False;
      elsif Length (Data) = 0 then
         declare
            Path : constant String := FS.Join (To_String (Item.Root), File_Name (Kind));
         begin
            return not FS.Is_Link (Path) and then (not Ada.Directories.Exists (Path) or else FS.Delete_File (Path));
         end;
      elsif Kind = Workspace and then
        (not Enabled (Item) or else Settings.Get (Item.Prefs.Display, Settings.Restore_Tabs) = 0)
      then
         return False;
      end if;
      return Commit (Item, File_Name (Kind), To_String (Data));
   end Publish;

   procedure Load_Settings (Item : in out Store; Data : String) is separate;

   procedure Load_History (Item : in out Store; Data : String) is separate;

   function Unix_Time return Long_Long_Integer is
      use type Ada.Calendar.Time;
      Epoch : constant Ada.Calendar.Time := Ada.Calendar.Formatting.Time_Of (1970, 1, 1, 0, 0, 0);
   begin
      return Long_Long_Integer (Ada.Calendar.Clock - Epoch);
   end Unix_Time;

   function Save (Item : Store; List : Lists.Vector; Visible : Natural) return Boolean;

   procedure Prune (Item : in out Store; OK : out Boolean) is
      Days : constant Integer := Settings.Get (Item.Prefs.Display, Settings.Retention_Days);
      Oldest : constant Long_Long_Integer := Unix_Time - Long_Long_Integer (Days) * 86_400;
      Max : constant Positive := Settings.Get (Item.Prefs.Display, Settings.Recent_Limit);
      Kept : Lists.Vector;
      Visible : Natural := 0;
   begin
      OK := True;
      if not Enabled (Item) then
         return;
      end if;
      for I in 1 .. Item.Records.Last_Index loop
         if Days = 0 or else Item.Records (I).Saved_At >= Oldest then
            Kept.Append (Item.Records.Element (I));
            if I <= Item.Visible and Visible < Max then
               Visible := Visible + 1;
            end if;
         end if;
      end loop;
      if Kept.Last_Index < Item.Records.Last_Index or else Visible /= Item.Visible then
         Item.Visible := Visible;
         Item.Records.Move (Kept);
         OK := Save (Item, Item.Records, Visible);
      end if;
   end Prune;

   Marker : constant String := "session.key";
   function Window_File (Index : Window_Index) return String is
     ("tabs-" & Ada.Strings.Fixed.Trim (Index'Image, Ada.Strings.Both) & ".v1");

   function Session_Lock (Guard : in out Store; Folder : String) return Boolean is
      Path : constant String := FS.Join (Folder, "session.lock");
   begin
      if Folder = "" or else FS.Is_Link (Folder) or else FS.Is_Link (Path) or else
        Hostkit.Locks.Acquire (Path, Hostkit.Locks.Lock_Exclusive, True, Guard.Guard) /= Hostkit.Locks.Lock_Ok
      then
         return False;
      end if;
      Guard.Root := To_Unbounded_String (Folder);
      return True;
   end Session_Lock;

   function Permitted (Item : in out Store; Folder : String) return Boolean is
      Data : Name;
      OK : Boolean;
   begin
      Read (FS.Join (Folder, Settings_File), 1_048_576, Data, OK);
      if not OK or else Length (Data) = 0 then
         return False;
      end if;
      Load_Settings (Item, To_String (Data));
      return Item.Settings_OK and then Item.Remember and then
        Settings.Get (Item.Prefs.Display, Settings.Restore_Tabs) = 1;
   end Permitted;

   procedure Join_Session (Item : in out Store; Folder : String) is
      Guard : Store;
      Path : constant String := FS.Join (Folder, Marker);
   begin
      if Session_Lock (Guard, Folder) and then Permitted (Item, Folder) and then not FS.Is_Link (Path)
        and then (Ada.Directories.Exists (Path) or else Commit (Guard, Marker, "1"))
      then
         Item.Session_Key := Revision (Path);
      end if;
      Item.Remember := False;
   end Join_Session;

   function Joined (Item : Store) return Boolean is (Length (Item.Session_Key) > 0);

   function Read_Window (Folder : String; Index : Window_Index) return Name is
      Guard : Store;
      Data : Name;
      OK : Boolean;
   begin
      if Session_Lock (Guard, Folder) and then Permitted (Guard, Folder) then
         Read (FS.Join (Folder, Window_File (Index)), 4_194_304, Data, OK);
         if OK then
            return Data;
         end if;
      end if;
      return Null_Unbounded_String;
   end Read_Window;

   function Save_Window (Item : Store; Folder : String; Index : Window_Index; Data : Name) return Boolean is
      Guard : Store;
      Path : constant String := FS.Join (Folder, Marker);
   begin
      if not Joined (Item) or else not Session_Lock (Guard, Folder) then
         return False;
      elsif FS.Is_Link (Path) or else not Ada.Directories.Exists (Path) or else
        Revision (Path) /= Item.Session_Key or else not Permitted (Guard, Folder)
      then
         return True;
      end if;
      return Length (Data) in 1 .. 4_194_304 and then Commit (Guard, Window_File (Index), To_String (Data));
   end Save_Window;

   function Clear_Windows (Item : Store) return Boolean is
      Guard : Store;
      Folder : constant String := To_String (Item.Root);
      OK : Boolean;
      procedure Remove (File : String) is
         Path : constant String := FS.Join (Folder, File);
      begin
         OK := not FS.Is_Link (Path) and then (not Ada.Directories.Exists (Path) or else FS.Delete_File (Path))
           and then OK;
      end Remove;
   begin
      if not Owns_History (Item) or else not Session_Lock (Guard, Folder) then
         return False;
      end if;
      OK := Publish (Item, Workspace, Null_Unbounded_String);
      Remove (Marker);
      for I in Window_Index loop
         Remove (Window_File (I));
      end loop;
      return OK;
   end Clear_Windows;

   procedure Initialize (Item : in out Store; Folder : String) is
      Data : Name;
      OK : Boolean;
   begin
      if Folder = "" or else not Hostkit.Private_Paths.Ensure_Directory (Folder) then
         return;
      end if;
      declare
         Lock : constant String := FS.Join (Folder, "writer.lock");
      begin
         if FS.Is_Link (Lock) or else Hostkit.Locks.Acquire
           (Lock, Hostkit.Locks.Lock_Exclusive, False, Item.Guard) /= Hostkit.Locks.Lock_Ok
         then
            if not FS.Is_Link (Lock) then
               Join_Session (Item, Folder);
            end if;
            return;
         end if;
      end;
      Item.Root := To_Unbounded_String (Folder);
      Read (FS.Join (Folder, Settings_File), 1_048_576, Data, OK);
      if OK and then Length (Data) > 0 then
         Load_Settings (Item, To_String (Data));
      else
         Item.Settings_OK := OK;
      end if;
      Read (FS.Join (Folder, History_File), 4_194_304, Data, OK);
      if OK and then Length (Data) > 0 then
         Load_History (Item, To_String (Data));
      else
         Item.History_OK := OK;
      end if;
      Prune (Item, OK);
      if not OK then
         Item.History_OK := False;
      end if;
   end Initialize;

   function Options (Item : Store) return Preferences is (Item.Prefs);

   function Serialized (Value : Settings.Values) return String is
      Result : Name;
   begin
      Append (Result, "window_width =" & Settings.Geometry (Value).Width'Image & ASCII.LF);
      Append (Result, "window_height =" & Settings.Geometry (Value).Height'Image & ASCII.LF);
      Append (Result, "output_id = """ & Settings.Output_Id (Value) & """" & ASCII.LF);
      for Key in Settings.Stored_Field loop
         Append (Result, Ada.Characters.Handling.To_Lower (Key'Image) & " =" &
                 Settings.Get (Value, Key)'Image & ASCII.LF);
      end loop;
      for Command in Settings.Shortcut loop
         Append (Result, "key_" & Ada.Characters.Handling.To_Lower (Command'Image) &
                 " = """ & Settings.Binding (Value, Command) & """" & ASCII.LF);
      end loop;
      return To_String (Result);
   end Serialized;

   function Commit_Settings (Item : Store; Remember : Boolean; Value : Preferences) return Boolean is
     (Item.Settings_OK and then Commit
        (Item, Settings_File, "schema = 1" & ASCII.LF & "remember = " & (if Remember then "true" else "false") &
         ASCII.LF & "volume =" & Value.Volume'Image & ASCII.LF & "muted = " &
         (if Value.Muted then "true" else "false") & ASCII.LF & Serialized (Value.Display)));

   procedure Configure
     (Item : in out Store; Value : Preferences; OK : out Boolean; Recording : Consent := Preserve)
   is
      Keep : constant Boolean := (if Recording = Preserve then Item.Remember else Recording = Enable);
   begin
      OK := (Recording /= Enable or else Item.History_OK) and then Commit_Settings (Item, Keep, Value);
      if OK then
         Item.Remember := Keep;
         Item.Prefs := Value;
         Prune (Item, OK);
         if not Keep or Settings.Get (Value.Display, Settings.Restore_Tabs) = 0 then
            OK := Clear_Windows (Item) and OK;
         end if;
      end if;
   end Configure;

   procedure Set_Enabled (Item : in out Store; Value : Boolean; OK : out Boolean) is
   begin
      Configure (Item, Item.Prefs, OK, (if Value then Enable else Disable));
   end Set_Enabled;

   function Save (Item : Store; List : Lists.Vector; Visible : Natural) return Boolean is
      Data : Name := To_Unbounded_String ("{""schema"":1,""recent"":[");
      function Quote (Value : Name) return String is ('"' & Jsonlib.Serializers.Escape (To_String (Value)) & '"');
   begin
      for I in 1 .. List.Last_Index loop
         if I = Visible + 1 then
            Append (Data, "],""resume"":[");
         elsif I > 1 then
            Append (Data, ",");
         end if;
         Append (Data, "{""path"":" & Quote (List (I).Path) & ",""revision"":" & Quote (List (I).Signature) &
                       ",""ns"":" & List (I).Position.Value'Image &
                       ",""video"":" & List (I).Video'Image & ",""audio"":" & List (I).Audio'Image &
                       ",""subtitle"":" & List (I).Subtitles'Image & ",""saved_at"":" & List (I).Saved_At'Image & "}");
      end loop;
      return Item.History_OK and then Length (Data) <= 4_194_302
        and then Commit (Item, History_File, To_String (Data) & "]}");
   end Save;

   procedure Clear (Item : in out Store; OK : out Boolean) is
   begin
      OK := Clear_Windows (Item) and then Save (Item, Lists.Empty_Vector, 0);
      if OK then
         Item.Records.Clear;
         Item.Visible := 0;
      end if;
   end Clear;

   procedure Record_Position
     (Item : in out Store; Path : String; Original : Name; State : Commands.Snapshot; OK : out Boolean)
   is
      Full : constant String := Ada.Directories.Full_Name (Path);
      List : Lists.Vector;
      PTS : Commands.Time := State.Position;
      Visible : Positive := 1;
      function Selected (List : Commands.Selection) return Videolib.Track_Id is
        (if List.Current in 1 .. List.Count then List.Tracks (List.Current) else Videolib.No_Track);
   begin
      OK := False;
      if not Enabled (Item) or else Full'Length > 4_096 or else not Guikit.Utf8.Is_Valid (Full)
        or else Length (Original) = 0 or else Original /= Revision (Path)
      then
         return;
      end if;
      if State.State not in Commands.Paused | Commands.Playing or else not PTS.Known or else PTS.Value <= 0
        or else (State.Length.Known and then PTS.Value >= State.Length.Value)
      then
         PTS := (others => <>);
      end if;
      List.Append (Bookmark'(To_Unbounded_String (Full), Original, PTS, Selected (State.Video),
                            Selected (State.Audio), Selected (State.Text_Tracks),
                            Unix_Time));
      Prune (Item, OK);
      if not OK then
         return;
      end if;
      for I in 1 .. Item.Records.Last_Index loop
         declare
            B : Bookmark renames Item.Records (I);
         begin
            if B.Path /= Full and List.Last_Index < Resume_Limit then
               List.Append (B);
               if I <= Item.Visible and Visible < Settings.Get (Item.Prefs.Display, Settings.Recent_Limit) then
                  Visible := Visible + 1;
               end if;
            elsif B.Path = Full and B.Signature = Original and State.State = Commands.Ready then
               --  Opening paused promotes the item without losing the previous playback session.
               List.Replace_Element (1, (B with delta Saved_At => List.First_Element.Saved_At));
            end if;
         end;
      end loop;
      OK := Save (Item, List, Visible);
      if OK then
         Item.Visible := Visible;
         Item.Records.Move (List);
      end if;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error => OK := False;
   end Record_Position;

   function Resume (Item : Store; Path : String) return Commands.Time is
      Full : Name;
   begin
      if Enabled (Item) then
         Full := To_Unbounded_String (Ada.Directories.Full_Name (Path));
         for B of Item.Records loop
            if B.Path = Full and then B.Signature = Revision (Path) then
               return B.Position;
            end if;
         end loop;
      end if;
      return (others => <>);
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error => return (others => <>);
   end Resume;

   procedure Restore_Tracks (Item : Store; Path : String; State : in out Commands.Snapshot) is
      procedure Select_Id (List : in out Commands.Selection; Id : Videolib.Track_Id) is
         use type Videolib.Track_Id;
      begin
         for I in 1 .. List.Count loop
            if Id /= Videolib.No_Track and then List.Tracks (I) = Id then
               List.Current := I;
               exit;
            end if;
         end loop;
      end Select_Id;
      Full : Name;
   begin
      if Enabled (Item) then
         Full := To_Unbounded_String (Ada.Directories.Full_Name (Path));
         for B of Item.Records loop
            if B.Path = Full and then B.Position.Known
              and then B.Signature = Revision (Path)
            then
               Select_Id (State.Video, B.Video);
               Select_Id (State.Audio, B.Audio);
               Select_Id (State.Text_Tracks, B.Subtitles);
               return;
            end if;
         end loop;
      end if;
   exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error => null;
   end Restore_Tracks;

   function Recent (Item : Store; Index : Positive) return String is
     (if Enabled (Item) and then Index <= Item.Visible then To_String (Item.Records (Index).Path) else "");
end Movies.History;
