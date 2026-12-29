with Ada.Directories;
with Movies.Local_Path;
with Hostkit.Fs;
with Hostkit.Audio_Output;
with Movies.Settings;
with Hostkit.Path_Text;

package body Movies.Chooser is
   package D renames Ada.Directories;
   package Sorter is new Names.Generic_Sorting;
   use Ada.Strings.Unbounded;
   use type D.File_Kind;

   function Allowed (Value : String) return Boolean renames Movies.Local_Path;

   protected body Mailbox is
      procedure Request (Folder : String; Outputs : Boolean := False) is
      begin
         Cancel;
         if not Stopped and then Folder'Length <= 4_096 then
            Name := To_Unbounded_String (Folder);
            Devices := Outputs;
            Pending := True;
         end if;
      end Request;

      procedure Cancel (Closing : Boolean := False) is
      begin
         Stopped := Stopped or Closing;
         Pending := False;
         Ready := False;
         Discard := True;
         Result.Rows.Clear;
      end Cancel;

      procedure Poll (Item : in out Listing; Changed : out Boolean) is
      begin
         Changed := Ready;
         if Ready then
            Item.Rows.Move (Result.Rows);
            Item.Folder := Result.Folder;
            Item.Partial := Result.Partial;
            Item.Selected := 0;
            Ready := False;
         end if;
      end Poll;

      entry Take (Folder : out Unbounded_String; Done, Outputs : out Boolean) when Pending or Stopped is
      begin
         Done := Stopped;
         Folder := Name;
         Outputs := Devices;
         Pending := False;
         Discard := Stopped;
      end Take;

      function Cancelled return Boolean is (Discard);

      procedure Publish (Item : in out Listing) is
      begin
         if not Discard then
            Result.Rows.Move (Item.Rows);
            Result.Folder := Item.Folder;
            Result.Partial := Item.Partial;
            Ready := True;
         end if;
      end Publish;
   end Mailbox;

   procedure Scan (Item : out Listing; Folder : String; Bus : access Mailbox) is
      Cursor : D.Search_Type;
      Row : D.Directory_Entry_Type;
      Started : Boolean := False;
      Folders, Files : Names.Vector;
   begin
      Item := (others => <>);
      if Folder /= "" and then not Allowed (Folder) then
         return;
      end if;
      Item.Folder := To_Unbounded_String (if Folder = "" then D.Current_Directory else D.Full_Name (Folder));
      D.Start_Search (Cursor, To_String (Item.Folder), "", [D.Ordinary_File | D.Directory => True, others => False]);
      Started := True;
      for I in 1 .. 1_024 loop
         exit when (Bus /= null and then Bus.Cancelled) or else not D.More_Entries (Cursor);
         D.Get_Next_Entry (Cursor, Row);
         declare
            Name : constant String := D.Simple_Name (Row);
         begin
            if Allowed (Name) and then Name (Name'First) /= '.' and then not Hostkit.Fs.Is_Link (D.Full_Name (Row)) then
               if D.Kind (Row) = D.Directory then
                  Folders.Append (Name & "/");
               else
                  Files.Append (Name);
               end if;
            end if;
         end;
      end loop;
      Item.Partial := (Bus /= null and then Bus.Cancelled) or else D.More_Entries (Cursor);
      D.End_Search (Cursor);
      Started := False;
      Sorter.Sort (Folders);
      Sorter.Sort (Files);
      if Hostkit.Path_Text.Root_Length (To_String (Item.Folder)) < Length (Item.Folder) then
         Item.Rows.Append ("../");
      end if;
      Item.Rows.Append (Folders);
      Item.Rows.Append (Files);
   exception
      when D.Name_Error | D.Use_Error | D.Device_Error =>
         if Started then
            D.End_Search (Cursor);
         end if;
         Item.Partial := True;
   end Scan;

   procedure Browse (Item : out Listing; Folder : String := "") is
   begin
      Scan (Item, Folder, null);
   end Browse;

   task body Worker is
      Folder : Unbounded_String;
      Result : Listing;
      Done, Outputs : Boolean;
   begin
      loop
         Bus.Take (Folder, Done, Outputs);
         exit when Done;
         if Outputs then
            Result := (others => <>);
            for Id of Hostkit.Audio_Output.Devices loop
               if Settings.Valid_Output (To_String (Id)) then
                  Result.Rows.Append (To_String (Id));
               end if;
            end loop;
         else
            Scan (Result, To_String (Folder), Bus);
         end if;
         Bus.Publish (Result);
      end loop;
   end Worker;

   function Resolve (Item : Listing; Typed : String) return String is
      Base : constant String := To_String (Item.Folder);
      Value : constant String :=
        (if Typed = "" and then Item.Selected in 1 .. Item.Rows.Last_Index then Item.Rows.Element (Item.Selected)
         else Typed);
   begin
      if not Allowed (Value) then
         return "";
      elsif Value = "../" then
         return D.Containing_Directory (Base);
      elsif Base = "" or else Hostkit.Path_Text.Root_Length (Value) > 0 then
         return Value;
      else
         return Hostkit.Fs.Join (Base, Value);
      end if;
   exception
      when D.Use_Error | D.Name_Error => return "";
   end Resolve;
end Movies.Chooser;
