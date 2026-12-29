separate (Movies.Playback.Controller)
procedure Save_Tabs (Data : out History.Name; Index : Natural := 0) is
   Too_Large : exception;
   Result : History.Name;

   procedure Line (Value : String) is
   begin
      if Length (Result) + Value'Length + 1 > 4_194_304 then
         raise Too_Large;
      end if;
      Append (Result, Value);
      Append (Result, ASCII.LF);
   end Line;

   procedure Put
     (State : Snapshot; List : Queues.Vector; Version, Caption_Path, Caption_Version : History.Name;
      Forget : Boolean) is
      Keep : constant Boolean := Index /= 0 or not Forget;
      Position : constant V.Tick :=
        (if State.Seekable and State.Position.Known and State.State /= Ended and
           (Index /= 0 or Settings.Get (S.Prefs, Settings.Resume_Enabled) = 1)
         then State.Position.Value else 0);
   begin
      if not Keep or List.Is_Empty then
         Line ("0");
         return;
      end if;
      Line (List.Last_Index'Image);
      Line (State.Index'Image);
      Line (To_String (Version));
      Line (Position'Image);
      Line (State.Speed'Image);
      Line (State.Mode'Image);
      Line (State.Turns'Image);
      Line (State.Video.Current'Image);
      Line (State.Audio.Current'Image);
      Line (State.Text_Tracks.Current'Image);
      if State.External_Captions then
         Line ("external");
         Line (To_String (Caption_Path));
         Line (To_String (Caption_Version));
      end if;
      Line (Boolean'Image (State.Captions));
      for Item of List loop
         declare
            Name : constant String := Ada.Directories.Full_Name (To_String (Item.Path));
         begin
            if not Movies.Local_Path (Name) then
               raise Too_Large;
            end if;
            Line (Name);
         end;
      end loop;
   end Put;
begin
   if Index = 0 and Tabs.Count > 4_096 then
      raise Too_Large;
   end if;
   Line ("Movies 2");
   Line (if Index = 0 then Tabs.Count'Image else "1");
   Line (if Index = 0 then Tabs.Active'Image else "1");
   Line (if Index = 0 then Closed_Tabs.Last_Index'Image else "0");
   for I in 1 .. Tabs.Count loop
      if Index = 0 or Index = I then
         if I = Tabs.Active then
            Put (S, Items, Signature, External_Path, External_Version, Forget_Current);
         else
            Put (Slots (I).Status, Slots (I).Queue, Slots (I).Version,
                 Slots (I).Caption_Path, Slots (I).Caption_Version, Slots (I).Forget);
         end if;
      end if;
   end loop;
   if Index = 0 then
      for Slot of Closed_Tabs loop
         Line (Slot.Place'Image);
         Put (Slot.Status, Slot.Queue, Slot.Version, Slot.Caption_Path, Slot.Caption_Version, Slot.Forget);
      end loop;
   end if;
   Data := Result;
exception
   when Too_Large | Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
      Data := Null_Unbounded_String;
end Save_Tabs;
