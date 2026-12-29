separate (Movies.GUI)
function Session
  (Paths : Files.Vector; Hold, Live, Allow_Resume, Headless : Boolean; Frames : Natural := 0;
      Incoming : String := ""; Sandbox : String := "") return Outcome is
   use Ada.Real_Time;
   use type GPU.Texture_Source, Guikit.Device_Memory.Amount;
   Initial_Bytes : constant Guikit.Device_Memory.Amount := Guikit.Device_Memory.Used;
   Initial_Blocks : constant Natural := Guikit.Device_Memory.Blocks;
   Win : Handle;
   function Native return W.Window_Reference is (W.Window_Reference (Win));

   procedure Set_Window_Icon is
      use type Imagelib.Outcome;
      Path : constant String := Hostkit.Resources.Beside_Executable
        ("share/icons/hicolor/scalable/apps/org.movies.localplayer.svg");
      Side : constant := 128;
      Image : Imagelib.Image;
      Status : Imagelib.Outcome;
      Pixels : W.Icon.RGBA_Pixels (1 .. Side * Side * 4);
   begin
      if Path = "" then
         return;
      end if;
      Imagelib.Decode_File (Path, Image, Status, Max_Side => Side,
                            Bounds => (Side, Side * Side, 65_536));
      if Status /= Imagelib.Decoded or else Image.Width /= Side or else Image.Height /= Side
        or else Natural (Image.Pixels.Length) /= Pixels'Length
      then
         return;
      end if;
      for I in Pixels'Range loop
         Pixels (I) := Interfaces.Unsigned_8 (Image.Pixels.Element (I - 1));
      end loop;
      W.Icon.Set_Icon (Native, Pixels, Side, Side);
   end Set_Window_Icon;

   procedure Free is new Ada.Unchecked_Deallocation (Window, Handle);
   Bus : aliased Channel;
   Root : aliased constant String := (if Live then Sandbox else History.Directory);
   Worker : Controller (Bus'Access, (if Headless or Root = "" then null else Root'Access), Allow_Resume);
   Thumbs : aliased Previews.Mailbox;
   Decoder : Previews.Worker (Thumbs'Access);
   Folders : aliased Chooser.Mailbox;
   Browser : Chooser.Worker (Folders'Access);
   Device : GPU.Vulkan_Renderer;
   Font : Guikit.Text.Renderer;
   Saved : W.Full_Screen.Windowed_Place;
   Model : View;
   UI : Controls;
   Captured : Media.Picture;
   Captured_Id : Stamp;
   Started, Done, Ignore_Char : Boolean := False;
   Width, Height : Positive := 960;
   Pixel_Width, Pixel_Height : Natural := 0;
   Deadline : constant Ada.Real_Time.Time := Clock + Seconds (20 + Frames / 25);
   Started_At, Submitting : Ada.Real_Time.Time := Clock;
   Counted, Paired : Natural := 0;
   Last_PTS : Videolib.Tick := -1;
   Peak_Offset : Videolib.Tick := 0;
   Warm, Peak : Guikit.Device_Memory.Amount := 0;
   Streaming : Boolean := False;
   Result : Outcome := Fail;
   type Live_Phase is (Prepare, Scrub, Play_Clip, Switched, Adjust, Seeked, Verify,
                       Audio_Changed, Text_Changed, Resizing,
                       Expanded, Restored, Closed);
   Stage : Live_Phase := Prepare;
   Iteration : Natural := 0;
   Prior_Width : Natural := 0;
   Before_Switch : Stamp;
   Frozen : Snapshot;
   Checking_Tracks : Boolean := False;
   function Caption_Visible return Boolean is
      use type Guikit.Shared_Bytes.Bytes;
   begin
      return Length (Model.Status.Cue) /= 0 and then Model.Frame.Pixels /= Model.Clean.Pixels;
   end Caption_Visible;
   function Pixels_Match return Boolean is
      use type Interfaces.Unsigned_32;
      Image : Media.Picture renames Model.Frame;
      Origin : constant Natural :=
        (if Overlay_Controls (Model.Status, UI) then 0 elsif Show_Tabs (UI) then 34 + Tab_Height else 34);
      Area : constant Positive := (if Origin = 0 then Height else Height - Footer - Origin);
      Rect : constant Viewport.Rectangle :=
        Viewport.Place (Model.Clean.Width, Model.Clean.Height, Width, Area,
                        Settings.Get (Model.Status.Prefs, Settings.Zoom));
      RGBA, BGRA : Boolean := True;
      Count : Natural := 0;
   begin
      --  The Guikit sampler uses nearest filtering and either RGBA or BGRA swapchain storage.
      for Row in 1 .. 5 loop
         for Col in 1 .. 5 loop
            declare
               function Sample (Span, Size, N : Positive) return Natural is
                  Candidate : constant Natural := Span * N / 6;
               begin
                  if Span >= Size then
                     return ((2 * (Size * N / 6) + 1) * Span) / (2 * Size);
                  end if;
                  --  When shrinking, avoid a destination center exactly
                  --  between two texels. Either neighbor is legal there.
                  if (2 * Candidate + 1) * Size mod (2 * Span) = 0 and Candidate + 1 < Span then
                     return Candidate + 1;
                  end if;
                  return Candidate;
               end Sample;
               X : constant Natural := Sample (Rect.Width, Image.Width, Col);
               Y : constant Natural := Sample (Rect.Height, Image.Height, Row);
               PX : constant Integer := Rect.X + X;
               PY : constant Integer := Origin + Rect.Y + Y;
               SX : constant Natural := (2 * X + 1) * Image.Width / (2 * Rect.Width);
               SY : constant Natural := (2 * Y + 1) * Image.Height / (2 * Rect.Height);
               Base : constant Natural := 4 * (SY * Image.Width + SX);
               Pixel : Interfaces.Unsigned_32;
               function Close (Offset, Shift : Natural) return Boolean is
                 (abs (Integer (Interfaces.Shift_Right (Pixel, Shift) and 255) -
                       Integer (Guikit.Shared_Bytes.Element (Image.Pixels, Base + Offset))) <= 2);
            begin
               if PX in 0 .. Width - 1 and PY in 34 .. Height - Footer - 1 then
                  Pixel := GPU.Readback_Pixel (Device, PX, PY);
                  Count := Count + 1;
                  if not ((Close (1, 24) and Close (2, 16) and Close (3, 8)) or
                          (Close (3, 24) and Close (2, 16) and Close (1, 8))) then
                     Ada.Text_IO.Put_Line (Stage'Image & PX'Image & PY'Image & SX'Image & SY'Image &
                       " expected" & Guikit.Shared_Bytes.Element (Image.Pixels, Base + 1)'Image &
                       Guikit.Shared_Bytes.Element (Image.Pixels, Base + 2)'Image &
                       Guikit.Shared_Bytes.Element (Image.Pixels, Base + 3)'Image & " actual" &
                       Interfaces.Shift_Right (Pixel, 24)'Image &
                       Integer'Image (Integer (Interfaces.Shift_Right (Pixel, 16) and 255)) &
                       Integer'Image (Integer (Interfaces.Shift_Right (Pixel, 8) and 255)));
                  end if;
                  RGBA := RGBA and Close (1, 24) and Close (2, 16) and Close (3, 8);
                  BGRA := BGRA and Close (3, 24) and Close (2, 16) and Close (1, 8);
               end if;
            end;
         end loop;
      end loop;
      return Count > 0 and (RGBA or BGRA);
   end Pixels_Match;

   procedure Observe is separate;

   function Same_Presentation return Boolean is
     (Model.Status.State = Paused and then Model.Status.Id = Frozen.Id
      and then Model.Status.Position.Known and then Model.Status.Position.Value = Frozen.Position.Value
      and then Model.Status.Occurrence = Frozen.Occurrence
      and then Model.Status.Video.Current = Frozen.Video.Current
      and then Model.Status.Audio.Current = Frozen.Audio.Current);
   Next : Positive := 1;
   Pending : Files.Vector := Paths;
   Desktop_Menu : Taskbar.Menu;
   Batch_New : Boolean := False;
   Drop_Target : Natural := 0;
   Append_Only : Boolean := False;
   Confirm_After : Ada.Real_Time.Time := Ada.Real_Time.Time_First;
   Replace_Pressed : Boolean := False;

   Saving : Boolean := False;
   procedure Poll_Settings is
      Status : Videolib.Status_Code;
   begin
      if not Saving then
         return;
      end if;
      select
         Bus.Saved_Settings (Status);
      else
         return;
      end select;
      Saving := False;
      UI.Save_Error := Status;
      if Status = Videolib.Ok then
         UI.Rows.Clear;
         UI.Editing := False;
      end if;
      if Win /= null then
         Win.Dirty := True;
      end if;
   end Poll_Settings;

   procedure Send (Kind : Action; Path : String := ""; Target : Videolib.Tick := 0; Origin : Natural := 0) is
      Request : Command :=
        (Kind, Target, To_Unbounded_String (Path), Hold or Live, Model.Status.Id, UI.Draft, Origin);
      Accepted : Boolean;
   begin
      if Kind in New_Tab .. Close_Right then
         UI.First_Tab := 0;
         UI.Hover_Tab := 0;
      end if;
      if Kind in New_Tab .. Close_Right and then Kind /= Open_Tab and then not Headless
        and then Next <= Pending.Last_Index
        and then (Kind /= Close_Tab or else Target not in 0 | Videolib.Tick (Model.Status.Tabs.Active))
      then
         --  Finish submitting the current file batch before changing the destination queue.
         UI.Busy := True;
         return;
      end if;
      if Kind in Stop | Close_Media or else
        (Kind = Close_Tab and then Target in 0 | Videolib.Tick (Model.Status.Tabs.Active))
      then
         Pending.Clear;
         Batch_New := False;
         Drop_Target := 0;
         if Win /= null then
            Win.Drop.Pending.Clear;
         end if;
         Next := 1;
         Append_Only := False;
         UI.Busy := False;
      end if;
      if Kind = Save_Screenshot then
         Request.Source := Captured_Id;
         Bus.Capture (Request, Captured, Accepted, UI.Confirmation);
         UI.Busy := not Accepted;
         Captured := (others => <>);
      elsif Kind in Stop | Close_Media | Queue_Add or else Enabled (Model.Status, Request) then
         Bus.Send (Request, Accepted);
         UI.Busy := not Accepted;
      end if;
   end Send;

   procedure Save_Draft is
   begin
      Send (Apply_Settings, Target => Save_Dialog);
      Saving := not UI.Busy;
      if Headless then
         for Attempt in 1 .. 5_000 loop
            Poll_Settings;
            exit when not Saving;
            delay 0.001;
         end loop;
      end if;
   end Save_Draft;

   function Detail_Of (Node : D.Accessibility_Node) return D.Accessibility_Detail is
      use type D.Accessibility_Role;
   begin
      if Node.Role = D.Role_Text_Input then
         declare
            Value : constant Unbounded_String := (if UI.Popup.Kind = Palette then UI.Popup.Query else UI.Name);
            Caret : Natural := 0;
         begin
            for C of To_String (Value) loop
               if Character'Pos (C) not in 128 .. 191 then
                  Caret := Caret + 1;
               end if;
            end loop;
            return (Has_Content => True, Content => Value, Value => Value, Caret => Caret, others => <>);
         end;
      elsif Node.Role in D.Role_Slider | D.Role_Check_Box or UI.Editing then
         return (Value => Node.Description, others => <>);
      end if;
      return (others => <>);
   end Detail_Of;

   Last_Nodes : D.Accessibility_Node_Vectors.Vector;
   procedure Publish_Accessibility is
      use type D.Accessibility_Node_Vectors.Vector;
      Current : D.Accessibility_Node_Vectors.Vector := Nodes (Model.Status, UI, Width, Height);
   begin
      if Right_To_Left then
         Guikit.Mirroring.Mirror (Current, Width);
      end if;
      if Current /= Last_Nodes then
         declare
            More : D.Accessibility_Detail_Vectors.Vector;
            Tree : D.Accessibility_Node_Vectors.Vector;
         begin
            Tree.Append (D.Accessibility_Node'
              (Role => D.Role_Window, Name => To_Unbounded_String (Text ("title") &
                 (if UI.Editing then "  " & Text ("settings.button")
                  elsif not UI.Rows.Is_Empty then "  " & Panel_Title (UI, Width)
                  elsif Model.Status.Count > 0 then "  " & To_String (Model.Status.Title) else "")),
               Description => To_Unbounded_String (if UI.Editing then Text ("pref.settings")
                                                  else Status_Line (Model.Status, UI)),
               Width => Pixel_Width, Height => Pixel_Height, others => <>));
            for Item of Current loop
               Tree.Append (D.Accessibility_Node'
                 (Item with delta X => Item.X * Pixel_Width / Width, Y => Item.Y * Pixel_Height / Height,
                  Width => Item.Width * Pixel_Width / Width, Height => Item.Height * Pixel_Height / Height));
            end loop;
            More.Append (D.Accessibility_Detail'(others => <>));
            for Node of Current loop
               More.Append (Detail_Of (Node));
            end loop;
            Assist.Publish (1, Tree, More);
         end;
         Last_Nodes := Current;
      end if;
   end Publish_Accessibility;

   procedure Update_Controls (Status : Snapshot) is
      Timeout : constant Natural := Settings.Get (Status.Prefs, Settings.Hide_Seconds);
      Fullscreen : constant Boolean := W.Full_Screen.Is_Full_Screen (Native);
      Hidden : constant Boolean := Fullscreen and then Timeout > 0 and then Status.State = Playing
        and then Status.Has_Frame and then Status.Error = Videolib.Ok and then not Status.Silent_Prompt
        and then not UI.Keyboard and then not UI.Dragging and then not UI.Editing and then UI.Input = None
        and then UI.Rows.Is_Empty and then UI.Popup.Kind = Closed
        and then Win.Focused and then Clock >= Win.Activity + Seconds (Timeout);
      Tip : constant Boolean := (UI.Hover in Tile or UI.Hover_Tab > 0) and then not UI.Held and then not Hidden
        and then Clock >= Win.Activity + Milliseconds (450);
   begin
      if Tip /= UI.Tip then
         Win.Dirty := True;
         UI.Tip := Tip;
      end if;
      if UI.Fullscreen /= Fullscreen or UI.Hidden /= Hidden then
         UI.Fullscreen := Fullscreen;
         UI.Hidden := Hidden;
         Win.Set_Cursor_Mode (if Hidden then Glfw.Input.Mouse.Hidden else Glfw.Input.Mouse.Normal);
         Win.Dirty := True;
      end if;
   end Update_Controls;

   type Exchange_Operation is (Register, Poll, Begin_Move, Drag_Out, Unregister);
   Window_Store : History.Store;
   Window_Id, Outgoing, Sent, Last_Seen, Last_Notice : Unbounded_String;
   Restore_Number : constant Natural :=
     (if Incoming'Length > 1 and then Incoming (Incoming'First) = 'W'
      then Natural'Value (Incoming (Incoming'First + 1 .. Incoming'Last)) else 0);
   Receiving_Id : Unbounded_String := To_Unbounded_String (if Restore_Number = 0 then Incoming else "");
   Window_Number, Moving : Natural := 0;
   Expires, Next_Check : Ada.Real_Time.Time := Clock;
   Destination : Unbounded_String;
   Drop_X : Integer range -1 .. 10_000 := -1;
   procedure Exchange (Operation : Exchange_Operation; Source : Natural := 0) is separate;

   procedure Cleanup (Save_Window : Boolean := False) is separate;

   procedure Browse (Folder : String := "") is
   begin
      UI.Marked := [others => False];
      UI.Anchor := 0;
      UI.Mark_Count := 0;
      UI.Picker := (Folder => To_Unbounded_String (Folder), others => <>);
      Folders.Request (Folder);
      UI.Scanning := True;
   end Browse;

   procedure Desktop_Choice (Path : String) is
   begin
      if Path /= "" then
         Batch_New := False;
         Drop_Target := 0;
         Pending.Clear;
         Pending.Append (Path);
         Next := 1;
         Append_Only := False;
      end if;
   end Desktop_Choice;

   procedure Receive_Documents is
      Requested : constant Glfw.Open_Requests.Path_Vectors.Vector := Glfw.Open_Requests.Take;
   begin
      for Path of Requested loop
         if Chooser.Allowed (Path) then
            if Next > Pending.Last_Index then
               Desktop_Choice (Path);
            else
               Pending.Append (Path);
            end if;
         end if;
      end loop;
   end Receive_Documents;

   procedure Check_Folder is
      use type Hostkit.Fs.Entry_Kind;
   begin
      if Next = 1 and then Pending.Last_Index = 1 and then not Live and then not Append_Only then
         declare
            Path : constant String := Pending.First_Element;
         begin
            if Chooser.Allowed (Path) and then Hostkit.Fs.Kind_Of (Path) = Hostkit.Fs.Directory_Entry then
               UI.Popup.Kind := Closed;
               UI.Rows.Clear;
               UI.Input := File_Name;
               UI.Name := Null_Unbounded_String;
               Browse (Path);
               Pending.Clear;
               Drop_Target := 0;
               Batch_New := False;
            end if;
         end;
      end if;
   end Check_Folder;

   procedure Poll_Folder is
      Changed : Boolean;
   begin
      if UI.Scanning then
         Folders.Poll (UI.Picker, Changed);
         if Changed then
            UI.Scanning := False;
            if not Headless then
               Win.Dirty := True;
            end if;
         end if;
      end if;
   end Poll_Folder;

   procedure End_Drag (Cancelled : Boolean := True) is
   begin
      UI.Suppress_Release := Cancelled and UI.Dragging;
      Thumbs.Cancel;
      UI.Dragging := False;
      UI.Preview := (others => <>);
      UI.Target := (others => <>);
   end End_Drag;

   function Logical_X (X : Float; Span : Glfw.Size) return Float is
     (if Right_To_Left then Float (Span) - 1.0 - X else X);

   function Drop_Index return Natural is
      X, Y : Glfw.Input.Mouse.Coordinate;
      A, B : Glfw.Size;
   begin
      if not Show_Tabs (UI) then
         return 0;
      end if;
      Win.Get_Cursor_Pos (X, Y);
      Win.Get_Size (A, B);
      if A > 0 and then B > 0 and then Integer (Float (Y) * Float (Height) / Float (B)) in 34 .. 33 + Tab_Height then
         return Tab_At (Strip_At (Model.Status, UI, Width),
                        Integer (Logical_X (Float (X), A) * Float (Width) / Float (A)));
      end if;
      return 0;
   end Drop_Index;

   procedure Detach (Index : Positive; Dragged : Boolean := False) is
   begin
      Exchange ((if Dragged then Drag_Out else Begin_Move), Index);
   end Detach;
   function Tab_Input (E : Event) return Boolean is separate;
   procedure Dispatch (E : Event) is separate;
   procedure Native_Input (E : Event) is
      A, B : Glfw.Size;
   begin
      if Right_To_Left and then (E.Motion or E.Click or E.Wheel /= 0) then
         Win.Get_Size (A, B);
         Dispatch ((E with delta X => Logical_X (E.X, A)));
      else
         Dispatch (E);
      end if;
   end Native_Input;

   procedure Resize_And_Turn is
   begin
      Prior_Width := Width;
      Iteration := Iteration + 1;
      Win.Set_Size (Glfw.Size (562 + Iteration * 33), Glfw.Size (350 + Iteration * 19));
      Dispatch ((Key => K.G, others => <>));
      Stage := Resizing;
      Win.Dirty := True;
   end Resize_And_Turn;

   procedure Accessible_Action (Item : A11y.Hosts.Request) is separate;

   function Advance_Probe (Batch : GPU.Submission_Batch) return Boolean is separate;
   function Exercise return Outcome is separate;
   function Check_Transfer return Boolean is separate;
begin
   if Headless then
      Result := Exercise;
      Cleanup;
      return Result;
   elsif not Hostkit.Host.Has_Window_Server or else not Init (Font) then
      Cleanup;
      return Skip;
   end if;
   declare
      use type Hostkit.Host.Kind;
      Receiving : constant Boolean := Glfw.Open_Requests.Install;
   begin
      if not Live then
         Taskbar.Connect (Desktop_Menu);
      elsif Hostkit.Host.Current = Hostkit.Host.MacOS then
         declare
            Request : Glfw.Open_Requests.Path_Vectors.Vector;
         begin
            Request.Append (Ada.Directories.Full_Name (Paths.First_Element));
            if not Receiving or else not Glfw.Open_Requests.Send_Through_Host (Request)
              or else not Glfw.Open_Requests.Path_Vectors."=" (Request, Glfw.Open_Requests.Take)
            then
               Cleanup;
               return Fail;
            end if;
         end;
      end if;
   end;
   Glfw.Init;
   Started := True;
   Guikit.Device_Memory.Set_Limit (134_217_728);
   GPU.Configure_Window_Hints (Resizable => True, Visible => True);
   Taskbar.Name_Window;
   Win := new Window;
   loop
      select
         Bus.Initialized (Model);
         exit;
      or
         delay 0.250;
         if Worker'Terminated then
            Cleanup;
            return Fail;
         end if;
      end select;
   end loop;
   declare
      --  Give live probes a reproducible initial viewport on software Vulkan. The device probe
      --  subsequently exercises eight larger sizes and both fullscreen transitions.
      Size : constant Settings.Window_Size :=
        (if Live then (Width => 480, Height => 320) else Settings.Geometry (Model.Status.Prefs));
   begin
      W.Init (Native, Glfw.Size (Size.Width), Glfw.Size (Size.Height), Text ("title"));
   end;
   Set_Window_Icon;
   W.Show (Native);
   Exchange (Register);
   if Paths.Is_Empty and then Allow_Resume and then (Restore_Number = 0 or Restore_Number = Window_Number) then
      Send (Restore_Session, Origin => Restore_Number);
   end if;
   Assist.Start;
   Assist.Attach_Window (1, W.Native.Handle (Native));
   Drops.Watch (Native, Win.Drop'Access, 1_001);
   W.Enable_Callback (Native, W.Callbacks.Key);
   W.Enable_Callback (Native, W.Callbacks.Char);
   W.Enable_Callback (Native, W.Callbacks.Mouse_Button);
   W.Enable_Callback (Native, W.Callbacks.Mouse_Scroll);
   W.Enable_Callback (Native, W.Callbacks.Refresh);
   W.Enable_Callback (Native, W.Callbacks.Focus);
   W.Enable_Callback (Native, W.Callbacks.Mouse_Position);
   if Live then
      --  Feed the window's normal drop and key callbacks before playback.
      declare
         Dropped : Drops.Path_Vectors.Vector;
      begin
         for I in 1 .. 1_001 loop
            Dropped.Append (Paths.First_Element);
         end loop;
         Win.Drop.Receive (Dropped);
         if not Win.Drop.Overflow or not Win.Drop.Pending.Is_Empty then
            Cleanup;
            return Fail;
         end if;
         Dropped.Clear;
         Dropped.Append (Paths.First_Element);
         Win.Drop.Receive (Dropped);
      end;
      Win.Key_Changed (K.O, 0, K.Press, (others => False));
      Win.Character_Entered ('o');
      Win.Key_Changed (K.Escape, 0, K.Press, (others => False));
   end if;
   while not Done and then not W.Should_Close (Native) loop
      exit when Live and then Clock >= Deadline;
      declare
         Id : Guikit.Accessibility.Window_Id;
         Item : A11y.Hosts.Request;
      begin
         Assist.Service;
         Assist.Set_Active (1);
         while Assist.Next_Request (Id, Item) loop
            --  The host window occupies the first node. Local controls are one-based.
            if Item.Node > 1 then
               Accessible_Action ((Item with delta Node => Item.Node - 1));
            end if;
         end loop;
      end;
      Poll_Settings;
      Exchange (Poll);
      Taskbar.Refresh (Desktop_Menu, Bus);
      if UI.Desktop_Error /= Taskbar.Failed (Desktop_Menu) then
         UI.Desktop_Error := Taskbar.Failed (Desktop_Menu);
         Win.Dirty := True;
      end if;
      if not Live and then Next > Pending.Last_Index and then Win.Drop.Pending.Is_Empty then
         Receive_Documents;
         if Next > Pending.Last_Index then
            Desktop_Choice (Taskbar.Chosen);
         end if;
      end if;
      if not Win.Drop.Pending.Is_Empty then
         Append_Only := False;
         Drop_Target := Drop_Index;
         Batch_New := False;
         Pending.Move (Win.Drop.Pending);
         Next := 1;
      end if;
      if Win.Drop.Overflow then
         UI.Busy := True;
         Win.Dirty := True;
         Win.Drop.Overflow := False;
      end if;
      Check_Folder;
      while Next <= Pending.Last_Index loop
         if Next = 1 and (Drop_Target /= 0 or Batch_New) then
            Send (Open_Tab, Pending.Element (Next), Videolib.Tick (Drop_Target));
            if not UI.Busy then
               Drop_Target := 0;
               Batch_New := False;
            end if;
         else
            Send ((if Next = 1 and not Append_Only then Open_Files else Queue_Add), Pending.Element (Next));
         end if;
         exit when UI.Busy;
         Next := Next + 1;
      end loop;
      Poll_Folder;
      if Win.Lost_Focus then
         UI.Popup.Kind := Closed;
         UI.Press_Tab := 0;
         UI.Drag_Tab := 0;
         UI.Hover_Tab := 0;
         UI.Hover := Scrubber;
         UI.Held := False;
         End_Drag;
      elsif Win.Moved and Win.Count = 0 then
         declare
            Before : constant Button := UI.Hover;
            Highlight : constant Positive := UI.Popup.Index;
         begin
            Native_Input ((Motion => True, X => Win.Mouse_X, Y => Win.Mouse_Y, others => <>));
            Win.Dirty := Win.Dirty or UI.Drag_Tab > 0 or Before /= UI.Hover or Highlight /= UI.Popup.Index;
         end;
      end if;
      for I in 1 .. Win.Count loop
         if not (Win.Lost_Focus and Win.Queue (I).Click) then
            Native_Input (Win.Queue (I));
         end if;
      end loop;
      Win.Moved := False;
      Win.Lost_Focus := False;
      Win.Count := 0;
      if UI.Dragging then
         declare
            X, Y : Glfw.Input.Mouse.Coordinate;
            A, B : Glfw.Size;
            Target : Videolib.Tick;
         begin
            Win.Get_Cursor_Pos (X, Y);
            Win.Get_Size (A, B);
            if UI.Drag_Id /= Model.Status.Id or else A = 0 then
               End_Drag;
            else
               Target := At_Pixel (Model.Status.Length.Value,
                 Integer'Max (0, Integer'Min (Integer (Logical_X (Float (X), A)), Integer (A))), Integer (A));
               if not UI.Target.Known or else UI.Target.Value /= Target then
                  UI.Target := (True, Target);
                  declare
                     Video : Selection renames Model.Status.Video;
                  begin
                     Thumbs.Request
                       ((UI.Drag_Id, Model.Source, Target, Model.Revision,
                         Video => (if Video.Current > 0 then Video.Tracks (Video.Current) else Videolib.No_Track),
                         Frame_Mib => Settings.Get (Model.Status.Prefs, Settings.Frame_Mib),
                         Turns => Model.Status.Turns, others => <>));
                  end;
                  Win.Dirty := True;
               end if;
               if UI.Preview.Status /= Thumbs.Current.Status then
                  Win.Dirty := True;
               end if;
               UI.Preview := Thumbs.Current;
            end if;
         end;
      end if;
      declare
         FW, FH : Glfw.Size;
         Latest : constant View := Bus.Current;
         Batch : GPU.Submission_Batch;
         Status : GPU.Vulkan_Status;
      begin
         Update_Controls (Latest.Status);
         W.Get_Framebuffer_Size (Native, FW, FH);
         if not Win.Iconified and then FW in 240 .. 16_384 and then FH in 180 .. 16_384 and then
           (Win.Dirty or else Pixel_Width /= Natural (FW) or else Pixel_Height /= Natural (FH)
            or else Latest.Parcel /= Model.Parcel or else Latest.Receipt /= Model.Receipt
            or else Latest.Status /= (Model.Status with delta Metrics => Latest.Status.Metrics) or else
            Guikit.Shared_Bytes.Serial (Latest.Frame.Pixels) /= Guikit.Shared_Bytes.Serial (Model.Frame.Pixels))
         then
            if (Latest.Status.Id /= Model.Status.Id and UI.Panel in Information | Recents) or
              (UI.Panel = Recents and not Latest.Status.Remember) or
              (Latest.Status.Queue_Revision /= Model.Status.Queue_Revision and UI.Panel = Playlist)
            then
               UI.Rows.Clear;
               if UI.Popup.Kind = Queue_Row then
                  UI.Popup.Kind := Closed;
               end if;
            end if;
            if Latest.Status.Id /= Model.Status.Id then
               UI.Popup.Kind := Closed;
            end if;
            Model := Latest;
            Select_Locale (Settings.Get (Model.Status.Prefs, Settings.Locale));
            Guikit.Mirroring.Set_Mirrored_Layout (Right_To_Left);
            Pixel_Width := Positive (FW);
            Pixel_Height := Positive (FH);
            UI.Scale := Integer'Min (Settings.Get (Model.Status.Prefs, Settings.Interface_Scale),
                                     Integer'Min (Pixel_Width * 100 / 240, Pixel_Height * 100 / 180));
            Width := Pixel_Width * 100 / UI.Scale;
            Height := Pixel_Height * 100 / UI.Scale;
            Batch := Draw (Model, UI, Width, Height, Font);
            --  Guikit has already converted the logical coordinates to normalized vertices.
            Batch.Width := Pixel_Width;
            Batch.Height := Pixel_Height;
            Publish_Accessibility;
            if Model.Status.Has_Frame and not UI.Editing and UI.Rows.Is_Empty and UI.Input = None
              and Batch.Images /= GPU.Image_Ready
            then
               Result := Fail;
               exit;
            end if;
            GPU.Ensure_Ready (Device, Native, Pixel_Width, Pixel_Height);
            GPU.Set_Readback_Enabled (Device, Live and Frames = 0);
            if Frames > 0 then
               Submitting := Clock;
            end if;
            Status := GPU.Present_Frame (Device, Batch, Pixel_Width, Pixel_Height);
            Win.Dirty := Status = GPU.Vulkan_Present_Skipped;
            if (not Win.Dirty and Status /= GPU.Vulkan_Presented)
              or GPU.Diagnostics (Device).Icon_Atlas_Upload_Failed
            then
               Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "Vulkan " & Status'Image & " atlas_failed=" &
                 GPU.Diagnostics (Device).Icon_Atlas_Upload_Failed'Image);
               Result := Fail;
               exit;
            end if;
            if not Win.Dirty and then not Live then
               Result := Pass;
            elsif Frames > 0 and then not Win.Dirty then
               Observe;
            elsif Live and then not Win.Dirty then
               exit when not Advance_Probe (Batch);
            end if;
         end if;
      end;
      if Model.Status.State in Playing | Seeking then
         select
            Bus.Wait_For_Frame;
         or
            delay 0.008;
         end select;
         GPU.Poll_Events;
      else
         GPU.Wait_For_Events
           (if not Live and then not Win.Dirty and then not UI.Dragging and then not UI.Scanning
              and then Model.Status.State in Empty | Failed | Stopped | Ready | Paused | Ended
            then 0.060 else 0.012);
      end if;
   end loop;
   if Live and Result = Fail then
      Ada.Text_IO.Put_Line (Stage'Image & " " & Model.Status.State'Image & " " & Model.Status.Error'Image);
   end if;
   if Live and then Frames = 0 and then Result = Pass and then not Check_Transfer then
      Result := Fail;
      Ada.Text_IO.Put_Line ("tab transfer failed");
   end if;
   Cleanup (Save_Window => True);
   if Live then
      Ada.Text_IO.Put_Line ("device bytes" & Guikit.Device_Memory.Used'Image &
                            " blocks" & Guikit.Device_Memory.Blocks'Image);
      if Guikit.Device_Memory.Used /= Initial_Bytes or Guikit.Device_Memory.Blocks /= Initial_Blocks then
         return Fail;
      end if;
   end if;
   return Result;
exception
   when Glfw.Initialization_Exception =>
      Cleanup;
      return Skip;
   when others =>  --  AQ: audited exception boundary, release the window and propagate
      Cleanup;
      raise;
end Session;
