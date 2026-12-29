separate (Movies.Playback.Controller)
procedure Parse_Tabs (Data : History.Name; Importing : Boolean; Valid : out Boolean) is
   Cursor : Positive := 1;
   Invalid : exception;
   Positioned : Boolean;
   Place : Positive := Positive'Last;
   Parsed : Tab_Lists.Vector;
   Count, Active, Closed : Natural;

   function Line return String is
      First : constant Positive := Cursor;
   begin
      while Cursor <= Length (Data) and then Element (Data, Cursor) /= ASCII.LF loop
         Cursor := Cursor + 1;
         if Cursor - First > 4_096 then
            raise Invalid;
         end if;
      end loop;
      if Cursor > Length (Data) then
         raise Invalid;
      end if;
      Cursor := Cursor + 1;
      return Slice (Data, First, Cursor - 2);
   end Line;

   procedure Get is
      Slot : Parked;
      State : Snapshot renames Slot.Status;
   begin
      State.Count := Natural'Value (Line);
      if State.Count > 0 then
         State.Index := Positive'Value (Line);
         Slot.Version := To_Unbounded_String (Line);
         State.Position := (True, V.Tick'Value (Line));
         State.Speed := Positive'Value (Line);
         State.Mode := Repeat_Mode'Value (Line);
         State.Turns := Natural'Value (Line);
         State.Video.Current := Natural'Value (Line);
         State.Audio.Current := Natural'Value (Line);
         State.Text_Tracks.Current := Natural'Value (Line);
         declare
            Caption : constant String := Line;
         begin
            if Caption = "external" then
               Slot.Caption_Path := To_Unbounded_String (Line);
               Slot.Caption_Version := To_Unbounded_String (Line);
               if not Movies.Local_Path (To_String (Slot.Caption_Path)) or Length (Slot.Caption_Version) = 0 then
                  raise Invalid;
               end if;
               State.External_Captions := True;
               State.Captions := Boolean'Value (Line);
            else
               State.Captions := Boolean'Value (Caption);
            end if;
         end;
         if State.Index > State.Count or State.Position.Value < 0 or State.Speed not in 1 .. 6 | 8 | 16
           or Length (Slot.Version) = 0
         then
            raise Invalid;
         end if;
         State.Seekable := True;
         Slot.Unloaded := True;
         Slot.Returning := True;
         Slot.Navigation := State.Position;
         for I in 1 .. State.Count loop
            declare
               Path : constant String := Line;
            begin
               if not Movies.Local_Path (Path) then
                  raise Invalid;
               end if;
               Next_Occurrence := Next_Occurrence + 1;
               Slot.Queue.Append (Queue_Item'(Next_Occurrence, To_Unbounded_String (Path)));
            end;
         end loop;
         if Importing and then
           History.Revision (To_String (Slot.Queue (State.Index).Path)) /= Slot.Version
         then
            raise Invalid;
         end if;
      end if;
      Slot.Place := Place;
      Parsed.Append (Slot);
   end Get;
begin
   Valid := False;
   if Length (Data) > 4_194_304 then
      return;
   end if;
   declare
      Header : constant String := Line;
   begin
      Positioned := Header = "Movies 2";
      if not Positioned and Header /= "Movies 1" then
         return;
      end if;
   end;
   Count := Positive'Value (Line);
   Active := Positive'Value (Line);
   Closed := Natural'Value (Line);
   if Count > 4_096 or Active > Count or Closed > 25 or (Importing and (Count /= 1 or Closed /= 0)) then
      return;
   end if;
   for I in 1 .. Count + Closed loop
      if Positioned and I > Count then
         Place := Positive'Value (Line);
      end if;
      Get;
   end loop;
   if Cursor <= Length (Data) then
      return;
   end if;
   if Importing then
      Slots.Append (Parsed.First_Element);
   else
      Tabs := (Count => Count, Active => Active, Reopen => Closed > 0, others => <>);
      Tabs.Names := Tab_Names.To_Vector (Ada.Containers.Count_Type (Count));
      Slots.Clear;
      for I in 1 .. Count loop
         Slots.Append (Parsed.Element (I));
         if Slots (I).Status.Index > 0 then
            Tabs.Names (I) := Slots (I).Queue (Slots (I).Status.Index).Path;
         end if;
      end loop;
      Closed_Tabs.Clear;
      for I in Count + 1 .. Count + Closed loop
         Closed_Tabs.Append (Parsed (I));
      end loop;
   end if;
   Valid := True;
exception
   when Invalid | Constraint_Error | Ada.Directories.Name_Error | Ada.Directories.Use_Error => Valid := False;
end Parse_Tabs;
