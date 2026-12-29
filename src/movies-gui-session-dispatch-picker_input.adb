separate (Movies.GUI.Session.Dispatch)
procedure Picker_Input is
begin
   if Key = K.Escape then
      UI.Open_Separately := False;
      Captured := (others => <>);
      Folders.Cancel;
      UI.Scanning := False;
      UI.Input := None;
      UI.Mark_Count := 0;
      UI.Marked := [others => False];
   elsif UI.Input /= Device_Name and Key = K.L and Mods in 1 | 8 then
      UI.Picker.Selected := 0;
      UI.Mark_Count := 0;
      UI.Marked := [others => False];
      UI.Anchor := 0;
   elsif UI.Input /= Device_Name and ((Key = K.R and Mods in 1 | 8) or (Key = K.F5 and Mods = 0)) then
      Browse (To_String (UI.Picker.Folder));
   elsif UI.Input /= Device_Name and Key = K.Up and Mods = 4 then
      declare
         Parent : constant String := Chooser.Resolve (UI.Picker, "../");
      begin
         if Parent /= "" then
            UI.Name := Null_Unbounded_String;
            Browse (Parent);
         end if;
      end;
   elsif UI.Input in File_Name | Additional and Key = K.A and Mods in 3 | 10 then
      UI.Mark_Count := 0;
      UI.Marked := [others => False];
      UI.Anchor := 0;
   elsif UI.Input in File_Name | Additional and Key = K.I and Mods in 1 | 8 then
      declare
         Before : constant Marks := UI.Marked;
      begin
         UI.Marked := [others => False];
         UI.Mark_Count := 0;
         for I in 1 .. UI.Picker.Rows.Last_Index loop
            if not Before (I) then
               Mark_Files (I);
            end if;
         end loop;
         UI.Anchor := 0;
      end;
   elsif UI.Input in File_Name | Additional and E.Primary and Key in K.Space | K.A then
      Mark_Files (UI.Picker.Selected, All_Files => Key = K.A);
   elsif Key = K.Enter and UI.Mark_Count > 0 then
      Submit_Marked;
   elsif Key = K.Enter and UI.Input = Device_Name then
      declare
         Name : constant Unbounded_String :=
           (if UI.Picker.Selected in 1 .. UI.Picker.Rows.Last_Index then
               To_Unbounded_String (UI.Picker.Rows.Element (UI.Picker.Selected)) else UI.Name);
      begin
         if Enabled (S, (Kind => Select_Device, Path => Name, Source => S.Id, others => <>)) then
            Send (Select_Device, To_String (Name));
            Folders.Cancel;
            UI.Scanning := False;
            UI.Input := None;
         end if;
      end;
   elsif Key = K.Enter then
      declare
         use type Hostkit.Fs.Entry_Kind;
         Path : constant String := Chooser.Resolve (UI.Picker, To_String (UI.Name));
      begin
         if Path'Length in 1 .. 4_096 then
            if Hostkit.Fs.Kind_Of (Path) = Hostkit.Fs.Directory_Entry then
               Browse (Path);
               UI.Name := Null_Unbounded_String;
            else
               if UI.Input = PNG_Name and then Hostkit.Fs.Kind_Of (Path) = Hostkit.Fs.Ordinary_File_Entry then
                  UI.Confirmation := Media.PNG_Revision (Path);
                  if Length (UI.Confirmation) > 0 then
                     UI.Output_Path := To_Unbounded_String (Path);
                     Confirm_After := Clock + Milliseconds (500);
                     Replace_Pressed := False;
                     return;
                  end if;
               end if;
               Send ((case UI.Input is when File_Name =>
                        (if UI.Open_Separately or E.Primary then Open_Tab else Open_Files),
                      when PNG_Name => Save_Screenshot,
                      when Additional => Queue_Add, when others => Open_Subtitle), Path);
               UI.Open_Separately := False;
               Folders.Cancel;
               UI.Scanning := False;
               UI.Input := None;
            end if;
         end if;
      end;
   elsif Key = K.V and E.Primary and UI.Mark_Count = 0 then
      declare
         Value : constant String := W.Clipboard.Get (Win);
      begin
         if Value'Length <= 4_096 - Length (UI.Name) and then Guikit.Utf8.Is_Valid (Value) then
            UI.Picker.Selected := 0;
            Append (UI.Name, Value);
         end if;
      end;
   elsif Key in K.Up | K.Down and then not UI.Picker.Rows.Is_Empty then
      UI.Name := Null_Unbounded_String;
      UI.Picker.Selected := Integer'Max ((if UI.Input = Device_Name then 0 else 1),
        Integer'Min (UI.Picker.Rows.Last_Index,
        UI.Picker.Selected + (if Key = K.Up then -1 else 1)));
   elsif Key = K.Backspace and Length (UI.Name) > 0 then
      declare
         N : Positive := Length (UI.Name);
      begin
         while N > 1 and then Character'Pos (Element (UI.Name, N)) in 128 .. 191 loop
            N := N - 1;
         end loop;
         Delete (UI.Name, N, Length (UI.Name));
      end;
   elsif E.Code >= 32 and then UI.Mark_Count = 0 and then not Ignore_Char and then Length (UI.Name) <= 4_092 then
      UI.Picker.Selected := 0;
      Append (UI.Name, Guikit.Utf8.Encode (E.Code));
   end if;
   Ignore_Char := False;
end Picker_Input;
