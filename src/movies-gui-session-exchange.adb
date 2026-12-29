separate (Movies.GUI.Session)
procedure Exchange (Operation : Exchange_Operation; Source : Natural := 0) is
   --  Each process writes only its own locked directory. A transfer remains owned
   --  by the sender until the receiving controller publishes the matching receipt.
   subtype Number is Positive range 1 .. 16;
   function Digits_Of (N : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim (N'Image, Ada.Strings.Both));
   function Token return String is
     (Digits_Of (Long_Long_Integer (Window_Number)) & "-" &
      Digits_Of (Long_Long_Integer (Long_Long_Float (To_Duration (Clock - Time_Of (0, Time_Span_Zero))) * 1.0E6)));
   function Directory (I : Number) return String is
     (Hostkit.Fs.Join (Root, "window-" & Digits_Of (Long_Long_Integer (I))));
   function Field (Data : Unbounded_String; N : Positive) return String is
      Start : Positive := 1;
      Count : Positive := 1;
   begin
      for I in 1 .. Length (Data) loop
         if Element (Data, I) = ASCII.LF then
            if Count = N then
               return Slice (Data, Start, I - 1);
            end if;
            Count := Count + 1;
            Start := I + 1;
         end if;
      end loop;
      return "";
   end Field;
   procedure Cancel (Failed : Boolean) is
      Removed : constant Boolean := History.Publish (Window_Store, History.Offer, Null_Unbounded_String);
   begin
      Moving := 0;
      Sent := Null_Unbounded_String;
      Outgoing := Null_Unbounded_String;
      Destination := Null_Unbounded_String;
      if Failed or not Removed then
         UI.Busy := True;
         Win.Dirty := True;
      end if;
   end Cancel;
   procedure Advertise is
      X, Y : W.Coordinate;
      A, B : Glfw.Size;
      Notice : Unbounded_String;
   begin
      Win.Get_Position (X, Y);
      Win.Get_Size (A, B);
      Notice := Window_Id & ASCII.LF & X'Image & ASCII.LF & Y'Image & ASCII.LF & A'Image & ASCII.LF &
        B'Image & ASCII.LF & Destination & ASCII.LF & Sent & ASCII.LF & Model.Receipt & ASCII.LF;
      if Notice /= Last_Notice and then History.Publish (Window_Store, History.Location, Notice) then
         Last_Notice := Notice;
      end if;
   end Advertise;
   function Over_Window (Data : History.Name) return Boolean is
      X, Y : W.Coordinate;
      A, B : Glfw.Input.Mouse.Coordinate;
      DX, DY : Integer;
   begin
      Win.Get_Position (X, Y);
      Win.Get_Cursor_Pos (A, B);
      DX := Integer (X) + Integer (A) - Integer'Value (Field (Data, 2));
      DY := Integer (Y) + Integer (B) - Integer'Value (Field (Data, 3));
      return DX in 0 .. Positive'Value (Field (Data, 4)) - 1 and DY in 0 .. Positive'Value (Field (Data, 5)) - 1;
   exception
      when Constraint_Error => return False;
   end Over_Window;
   procedure Inspect_Window (I : Number) is
      Data : constant History.Name := History.Fetch (Directory (I), History.Location);
      Offer : constant String := Field (Data, 7);
   begin
      if Length (Data) = 0 then
         return;
      elsif Operation = Drag_Out then
         if Over_Window (Data) then
            Destination := To_Unbounded_String (Field (Data, 1));
         end if;
      elsif Length (Sent) > 0 and then Field (Data, 8) = Sent and then
        (Destination = Sent or else Field (Data, 1) = Destination)
      then
         Send (Finish_Move, To_String (Sent), Videolib.Tick (Moving));
         Cancel (UI.Busy);
      elsif Offer /= "" and then Last_Seen /= Offer and then
        (Field (Data, 6) = Window_Id or else (Receiving_Id = Offer and then Field (Data, 6) = Offer))
        and then Model.Status.Tabs.Count < Max_Tabs and then not Model.Status.Exporting
        and then Next > Pending.Last_Index and then Moving = 0
      then
         declare
            Parcel : constant History.Name := History.Fetch (Directory (I), History.Offer);
         begin
            if Index (Parcel, Offer & ASCII.LF) = 1 then
               Send (Import_Tab, To_String (Parcel));
               if not UI.Busy then
                  Last_Seen := To_Unbounded_String (Offer);
                  Receiving_Id := Null_Unbounded_String;
               end if;
            end if;
         end;
      end if;
   end Inspect_Window;
begin
   if Headless or Root = "" then
      return;
   elsif Operation = Register then
      if not Hostkit.Private_Paths.Ensure_Directory (Root) then
         return;
      end if;
      for I in Number loop
         History.Initialize (Window_Store, Directory (I));
         if History.Owns_History (Window_Store) then
            Window_Number := I;
            Window_Id := To_Unbounded_String (Token);
            Cancel (False);
            Advertise;
            exit;
         end if;
      end loop;
   elsif Window_Number = 0 then
      UI.Busy := Operation in Begin_Move | Drag_Out;
   elsif Operation = Unregister then
      Cancel (False);
      if not History.Publish (Window_Store, History.Location, Null_Unbounded_String) then
         UI.Busy := True;
      end if;
   elsif Operation in Begin_Move | Drag_Out then
      if Moving /= 0 or Model.Status.Exporting then
         UI.Busy := True;
         return;
      end if;
      Moving := Source;
      Outgoing := To_Unbounded_String (Token);
      Destination := Outgoing;
      Expires := Clock + Seconds (15);
      if Operation = Drag_Out then
         for I in Number loop
            if I /= Window_Number then
               Inspect_Window (I);
            end if;
         end loop;
      end if;
      Send (Export_Tab, To_String (Outgoing), Videolib.Tick (Source));
   elsif Clock >= Next_Check then
      Next_Check := Clock + Milliseconds (250);
      if Moving > 0 and Clock >= Expires then
         Cancel (True);
      elsif Moving > 0 and then Length (Sent) = 0 and then
        Index (Model.Parcel, To_String (Outgoing) & ASCII.LF) = 1
      then
         if History.Publish (Window_Store, History.Offer, Model.Parcel) then
            Sent := Outgoing;
            Advertise;
            if Destination = Sent and Live then
               Cancel (True);
            elsif Destination = Sent then
               declare
                  Args : Hostkit.String_Vectors.Vector;
               begin
                  Args.Append ("--receive-tab=" & Sent);
                  if not Hostkit.Process.Launch (Hostkit.Host.Executable_Path, Args) then
                     Cancel (True);
                  end if;
               end;
            end if;
         else
            Cancel (True);
         end if;
      end if;
      for I in Number loop
         if I /= Window_Number then
            Inspect_Window (I);
         end if;
      end loop;
      Advertise;
   end if;
end Exchange;
