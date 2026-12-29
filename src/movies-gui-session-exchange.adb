separate (Movies.GUI.Session)
procedure Exchange (Operation : Exchange_Operation; Source : Natural := 0) is
   --  Each process writes only its own locked directory. A transfer remains owned
   --  by the sender until the receiving controller publishes the matching receipt.
   subtype Number is History.Window_Index;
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
   Best : Long_Long_Integer := -1;
   Preview : Natural := 0;
   function Gap (Data : History.Name) return Natural is
      L : constant Strip_Layout := Strip_At (Model.Status, UI, Width);
      Fraction : Natural range 0 .. 10_000;
      X : Integer;
   begin
      Fraction := Natural'Value (Field (Data, 10));
      if Right_To_Left then
         Fraction := 10_000 - Fraction;
      end if;
      X := Integer (Long_Long_Float (Fraction) * Long_Long_Float (Width) / 10_000.0);
      return Natural'Min (L.Last + 1, L.First + Integer'Max (0, X - L.Left + L.Size / 2) / L.Size);
   exception
      when Constraint_Error => return 0;
   end Gap;
   procedure Cancel (Failed : Boolean) is
      Removed : constant Boolean := History.Publish (Window_Store, History.Offer, Null_Unbounded_String);
   begin
      Drop_X := -1;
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
        B'Image & ASCII.LF & Destination & ASCII.LF & Sent & ASCII.LF & Model.Receipt & ASCII.LF &
        Digits_Of (Long_Long_Integer (Long_Long_Float (To_Duration
          (Win.Focus_Time - Time_Of (0, Time_Span_Zero))) * 1.0E6)) & ASCII.LF & Drop_X'Image & ASCII.LF;
      if Notice /= Last_Notice and then History.Publish (Window_Store, History.Location, Notice) then
         Last_Notice := Notice;
      end if;
   end Advertise;
   procedure Consider (Data : History.Name) is
      X, Y : W.Coordinate;
      A, B : Glfw.Input.Mouse.Coordinate;
      DX, DY : Integer;
      Span : Positive;
      Focused : Long_Long_Integer;
   begin
      Win.Get_Position (X, Y);
      Win.Get_Cursor_Pos (A, B);
      DX := Integer (X) + Integer (A) - Integer'Value (Field (Data, 2));
      DY := Integer (Y) + Integer (B) - Integer'Value (Field (Data, 3));
      Span := Positive'Value (Field (Data, 4));
      Focused := (if Field (Data, 9) = "" then 0 else Long_Long_Integer'Value (Field (Data, 9)));
      if DX in 0 .. Span - 1 and then DY in 0 .. Positive'Value (Field (Data, 5)) - 1 and then Focused > Best then
         Best := Focused;
         Destination := To_Unbounded_String (Field (Data, 1));
         Drop_X := Integer (Long_Long_Float (DX) * 10_000.0 / Long_Long_Float (Span));
      end if;
   exception
      when Constraint_Error => null;
   end Consider;
   procedure Inspect_Window (I : Number) is
      Data : constant History.Name := History.Fetch (Directory (I), History.Location);
      Offer : constant String := Field (Data, 7);
   begin
      if Length (Data) = 0 then
         return;
      elsif Operation = Drag_Out or (UI.Drag_Tab > 0 and Moving = 0) then
         Consider (Data);
      elsif Offer = "" and then Field (Data, 6) = Window_Id then
         Preview := Gap (Data);
      elsif Length (Sent) > 0 and then Field (Data, 8) = Sent and then
        (Destination = Sent or else Field (Data, 1) = Destination)
      then
         Send (Finish_Move, To_String (Sent), Videolib.Tick (Moving));
         Cancel (UI.Busy);
      elsif Offer /= "" and then Last_Seen /= Offer and then
        (Field (Data, 6) = Window_Id or else (Receiving_Id = Offer and then Field (Data, 6) = Offer))
        and then not Model.Status.Exporting
        and then Next > Pending.Last_Index and then Moving = 0
      then
         declare
            Parcel : constant History.Name := History.Fetch (Directory (I), History.Offer);
         begin
            if Index (Parcel, Offer & ASCII.LF) = 1 then
               Send (Import_Tab, To_String (Parcel), Origin => Gap (Data));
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
         if Restore_Number = 0 or Restore_Number = I then
            History.Initialize (Window_Store, Directory (I));
         end if;
         if History.Owns_History (Window_Store) then
            Window_Number := I;
            Window_Id := To_Unbounded_String (Token);
            Cancel (False);
            Advertise;
            exit;
         end if;
      end loop;
      if Window_Number > 0 and then not Live and then Paths.Is_Empty and then Allow_Resume and then
        Restore_Number = 0 and then Model.Status.Remember and then
        Settings.Get (Model.Status.Prefs, Settings.Restore_Tabs) = 1
      then
         for I in Number loop
            if I /= Window_Number and then Length (History.Fetch (Directory (I), History.Location)) = 0
              and then Length (History.Read_Window (Root, I)) > 0
            then
               declare
                  Args : Hostkit.String_Vectors.Vector;
               begin
                  Args.Append (To_Unbounded_String ("--restore-window=" & Digits_Of (Long_Long_Integer (I))));
                  if not Hostkit.Process.Launch (Hostkit.Host.Executable_Path, Args) then
                     UI.Busy := True;
                  end if;
               end;
            end if;
         end loop;
      end if;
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
      Drop_X := -1;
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
      Next_Check := Clock + Milliseconds (if UI.Drag_Tab > 0 then 50 else 120);
      if Moving = 0 then
         Destination := Null_Unbounded_String;
         Drop_X := -1;
      end if;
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
      if UI.Join_Tab /= Preview then
         UI.Join_Tab := Preview;
         Win.Dirty := True;
      end if;
      Advertise;
   end if;
end Exchange;
