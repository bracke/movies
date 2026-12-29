separate (Movies.GUI)
procedure Shortcuts (UI : in out Controls; Mode : Panel_Kind) is
begin
   UI.Rows.Clear;
   UI.Panel := Mode;
   UI.Message := Null_Unbounded_String;
   UI.Assigning := False;
   for Command in Settings.Shortcut loop
      UI.Rows.Append (Info_Row'
        (To_Unbounded_String (Settings.Binding (UI.Draft, Command) & "    " & Settings.Caption (Command)), Quit, 0));
   end loop;
end Shortcuts;
