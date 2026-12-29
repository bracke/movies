separate (Movies.GUI.Session)
procedure Cleanup (Save_Window : Boolean := False) is
   Accepted : Boolean;
begin
   Exchange (Unregister);
   Folders.Cancel (True);
   Thumbs.Cancel (True);
   if Save_Window and then (not Live or Sandbox /= "") then
      declare
         X, Y : Glfw.Size;
         Request : Command := (Kind => Quit, Origin => Window_Number, others => <>);
      begin
         if W.Full_Screen.Is_Full_Screen (Native) then
            X := Glfw.Size (Saved.Width);
            Y := Glfw.Size (Saved.Height);
         else
            W.Get_Size (Native, X, Y);
         end if;
         if X in 320 .. 7_680 and Y in 240 .. 4_320 then
            Settings.Resize (Request.Prefs, (Integer (X), Integer (Y)));
            Request.Target := Save_Window_Size;
         end if;
         Bus.Send (Request, Accepted);
      end;
   else
      Bus.Send ((Kind => Quit, others => <>), Accepted);
   end if;
   if Started then
      Started := False;
      if Save_Window and not Live then
         --  Quit preserves queued privacy commands. Apply those before GLFW releases the Dock menu.
         while not Worker'Terminated loop
            delay 0.002;
         end loop;
         Taskbar.Refresh (Desktop_Menu, Bus, Drain => True);
         if Taskbar.Failed (Desktop_Menu) then
            Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Text ("taskbar.error"));
         end if;
      end if;
      Assist.Forget (1);
      Assist.Stop;
      GPU.Shutdown (Device);
      if Win /= null then
         if W.Initialized (Native) then
            if UI.Hidden then
               Win.Set_Cursor_Mode (Glfw.Input.Mouse.Normal);
            end if;
            Drops.Forget (Native);
            W.Destroy (Native);
         end if;
         Free (Win);
      end if;
      Glfw.Shutdown;
   end if;
end Cleanup;
