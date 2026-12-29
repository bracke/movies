with Ada.Strings.Fixed;
with Glfw;
with Hostkit.Host;
with Hostkit.Path_Text;
with Hostkit.Process;
with Interfaces.C;
with Movies.Chooser;
with Movies.Localization;

package body Movies.Taskbar is
   use Ada.Strings.Unbounded;
   package Tasks renames Hostkit.App_Tasks;
   package Paths renames Hostkit.Path_Text;
   package Process renames Hostkit.Process;
   Desktop : constant String := "movies";

   procedure Name_Window is
      procedure Hint (Key : Interfaces.C.int; Value : Interfaces.C.char_array)
        with Import, Convention => C, External_Name => "glfwWindowHintString";
      Name : constant Interfaces.C.char_array := Interfaces.C.To_C (Desktop);
      Major, Minor, Revision : Natural;
   begin
      Hint (16#0002_4001#, Name); --  X11 class and instance
      Hint (16#0002_4002#, Name);
      Glfw.Version (Major, Minor, Revision);
      if Major > 3 or (Major = 3 and Minor >= 4) then
         Hint (16#0002_6001#, Name); --  Wayland app id since GLFW 3.4
      end if;
   end Name_Window;

   function Valid (Path : String) return Boolean is
     (Chooser.Allowed (Path) and then Paths.Root_Length (Path) > 0);

   function Actions (Items : Playback.Queues.Vector) return Tasks.Task_Vectors.Vector is
      Result : Tasks.Task_Vectors.Vector;
      procedure Add (Path : String; Folder : Boolean) is
         Item : Tasks.App_Task;
         Leaf : constant String := Paths.Leaf (Path);
      begin
         if not Valid (Path) or else (for some Other of Result => Other.Description = Path) then
            return;
         end if;
         Item.Title := To_Unbounded_String
           ((if Folder then Localization.Text ("taskbar.folder") & " " else "") &
            (if Leaf = "" then Path else Leaf));
         Item.Description := To_Unbounded_String (Path);
         Item.Arguments.Append (To_Unbounded_String ("--"));
         Item.Arguments.Append (Item.Description);
         Result.Append (Item);
      end Add;
   begin
      for Movie of Items loop
         if Valid (To_String (Movie.Path)) then
            Add (To_String (Movie.Path), False);
            Add (Paths.Parent (To_String (Movie.Path)), True);
         end if;
      end loop;
      return Result;
   end Actions;

   task body Delivery is
      Program_Name : Unbounded_String;
      Work : Update;
      OK : Boolean;
      function Send (Args : Hostkit.String_Vectors.Vector) return Boolean is
      begin
         if Args.Is_Empty then
            return True;
         end if;
         if Length (Program_Name) = 0 then
            Program_Name := To_Unbounded_String (Process.Locate ("dbus-send"));
         end if;
         for Attempt in 1 .. 3 loop
            if Length (Program_Name) > 0 and then
              Process.Run_Captured (To_String (Program_Name), Args, Stdout_Path => "/dev/null",
                                    Stderr_Path => "/dev/null", Timeout_Ms => 1_000).Exit_Status = 0
            then
               return True;
            end if;
            exit when Attempt = 3;
            delay 0.1;
         end loop;
         return False;
      end Send;
   begin
      loop
         select
            accept Submit (Changes : Update) do
               Work := Changes;
            end Submit;
         or
            terminate;
         end select;
         --  A late access notification must never undo a later removal.
         OK := Send (Work.Clear) and then Send (Work.Folder) and then Send (Work.Movie);
         Work := (others => <>);
         select
            accept Result (Success : out Boolean) do
               Success := OK;
            end Result;
         or
            terminate;
         end select;
      end loop;
   end Delivery;

   function Failed (State : Menu) return Boolean is (State.Error);

   procedure Connect (State : in out Menu) is
      Desktops : Unbounded_String;
   begin
      if not Process.Environment_Value ("XDG_CURRENT_DESKTOP", Desktops)
        or else Ada.Strings.Fixed.Index (":" & To_String (Desktops) & ":", ":KDE:") = 0
      then
         return;
      end if;
      State.KDE := True;
      declare
         Program : constant String := Process.Locate ("dbus-send");
         Args : Hostkit.String_Vectors.Vector;
      begin
         if Program = "" then
            return;
         end if;
         --  A cold Activity Manager can discard the first event during activation.
         --  Wait for one path-free reply at startup. Fall back to actions on failure.
         Args.Append (To_Unbounded_String ("--session"));
         Args.Append (To_Unbounded_String ("--print-reply"));
         Args.Append (To_Unbounded_String ("--dest=org.kde.ActivityManager"));
         Args.Append (To_Unbounded_String ("/ActivityManager/Resources"));
         Args.Append (To_Unbounded_String ("org.freedesktop.DBus.Peer.Ping"));
         if Process.Run_Captured (Program, Args, Stdout_Path => "/dev/null", Stderr_Path => "/dev/null",
                                  Timeout_Ms => 1_500).Exit_Status = 0
         then
            State.Program := To_Unbounded_String (Program);
         end if;
      end;
   end Connect;

   --  KDE maintains its own Recent Documents and Recent Places sections.
   function Message (Path : String := "") return Hostkit.String_Vectors.Vector is
      Args : Hostkit.String_Vectors.Vector;
      procedure Add (Value : String) is
      begin
         Args.Append (To_Unbounded_String (Value));
      end Add;
   begin
      Add ("--session");
      Add ("--print-reply");
      Add ("--dest=org.kde.ActivityManager");
      if Path = "" then
         Add ("/ActivityManager/Resources/Scoring");
         Add ("org.kde.ActivityManager.ResourcesScoring.DeleteStatsForResource");
         Add ("string::any");
         Add ("string:" & Desktop);
         Add ("string:*");
      else
         Add ("/ActivityManager/Resources");
         Add ("org.kde.ActivityManager.Resources.RegisterResourceEvent");
         Add ("string:" & Desktop);
         Add ("uint32:0");
         Add ("string:" & Path);
         Add ("uint32:0");
      end if;
      return Args;
   end Message;

   function Prepare
     (State : in out Menu; Items : Playback.Queues.Vector; KDE, Forget, Accessed : Boolean) return Update
   is
      use type Playback.Queues.Vector;
      Result : Update;
   begin
      if State.Ready and then not Forget and then State.Last = Items and then not (KDE and Accessed) then
         return Result;
      end if;
      Result.Replace := not KDE or else not State.Ready or else Forget;
      if not KDE then
         Result.Recent := Actions (Items);
      else
         if Forget then
            Result.Clear := Message;
         end if;
         if Accessed and then not Items.Is_Empty then
            declare
               Path : constant String := To_String (Items.First_Element.Path);
            begin
               if Valid (Path) then
                  Result.Folder := Message (Paths.Parent (Path));
                  Result.Movie := Message (Path);
               end if;
            end;
         end if;
      end if;
      State.Last := Items;
      State.Ready := True;
      return Result;
   end Prepare;

   procedure Refresh (State : in out Menu; Bus : in out Playback.Channel; Drain : Boolean := False) is
      Items : Playback.Queues.Vector;
      Changed, Forget, Accessed : Boolean;
      procedure Collect is
         OK : Boolean;
      begin
         if Drain then
            State.Sender.Result (OK);
         else
            select
               State.Sender.Result (OK);
            else
               return;
            end select;
         end if;
         State.Waiting := False;
         State.Error := not OK;
         State.Ready := OK;
         State.Retry_Clear := State.Retry_Clear and not OK;
      end Collect;
   begin
      if State.Waiting then
         Collect;
         if State.Waiting then
            return;
         end if;
      end if;
      Bus.Take_Offer (Items, Changed, Forget, Accessed);
      if not Changed and not (Drain and State.Retry_Clear) then
         return;
      end if;
      if not Changed then
         Items := State.Last;
      end if;
      Forget := Forget or State.Retry_Clear;
      declare
         Changes : Update := Prepare (State, Items, Length (State.Program) > 0, Forget, Accessed);
      begin
         if State.KDE and Forget then
            --  Also clear older Activity Manager records when the startup ping failed.
            Changes.Clear := Message;
         end if;
         if not Changes.Clear.Is_Empty or not Changes.Movie.Is_Empty then
            State.Retry_Clear := not Changes.Clear.Is_Empty;
            State.Waiting := True;
            State.Ready := False;
            State.Sender.Submit (Changes);
            if Drain then
               Collect;
            end if;
         end if;
         if Changes.Replace then
            declare
               New_Window, Homepage : Tasks.App_Task;
               Standard : Tasks.Task_Vectors.Vector;
            begin
               New_Window.Title := To_Unbounded_String (Localization.Text ("taskbar.new"));
               New_Window.Arguments.Append (To_Unbounded_String ("--"));
               Standard.Append (New_Window);
               Homepage.Title := To_Unbounded_String (Localization.Text ("taskbar.homepage"));
               Homepage.Arguments.Append (To_Unbounded_String ("--homepage"));
               Standard.Append (Homepage);
               Tasks.Set (Standard, Localization.Text ("taskbar.recent"), Changes.Recent,
                          Desktop_Id => Desktop & ".desktop");
            end;
         end if;
      end;
   end Refresh;

   function Chosen return String is
      Found : Boolean;
      Item : Tasks.App_Task;
   begin
      Tasks.Take_Chosen (Found, Item);
      if Found and then Length (Item.Description) = 0 then
         --  On macOS Dock actions return here instead of starting another process.
         if not Process.Launch (Hostkit.Host.Executable_Path, Item.Arguments) then
            return "";
         end if;
      end if;
      return (if Found then To_String (Item.Description) else "");
   end Chosen;
end Movies.Taskbar;
