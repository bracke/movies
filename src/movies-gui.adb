with A11y.Hosts;
with Interfaces;
with Audiolib.Descriptions;
with Glfw.Open_Requests;
with Glfw.Windows.Native;
with Glfw.Windows.Icon;
with Hostkit.Resources;
with Imagelib;
with Textrender;
with Glfw.Windows.Clipboard;
with Hostkit.Fs;
with Movies.Chooser;
with Movies.Taskbar;
with Movies.History;
with Movies.Settings;
with Movies.Viewport;
with Guikit.Accessibility.Session;
with Ada.Real_Time;
with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Unchecked_Deallocation;
with Glfw.Input.Keys;
with Glfw.Input.Mouse;
with Glfw.Windows.Drop.Paths;
with Glfw.Windows.Full_Screen;
with Guikit.Device_Memory;
with Guikit.Draw;
with Guikit.Fonts;
with Guikit.Shared_Bytes;
with Guikit.Text;
with Guikit.Glyph_Icons;
with Guikit.Layout;
with Guikit.Widgets;
with Guikit.Mirroring;
with Guikit.Palette;
with Guikit.Command_Palette;
with Guikit.Unicode_Folding;
with I18N.Normalization;
with Guikit.Utf8;
with Guikit.Vulkan;
with Hostkit.Host;
with Hostkit.Process;
with Hostkit.Private_Paths;

with Movies.Commands; use Movies.Commands;
with Movies.Localization; use Movies.Localization;
with Movies.Media;
with Movies.Previews;
with Movies.Playback; use Movies.Playback;
with Videolib;
with Videolib.Capabilities;

package body Movies.GUI is
   package K renames Glfw.Input.Keys;
   package W renames Glfw.Windows;
   package Drops renames W.Drop.Paths;
   package GPU renames Guikit.Vulkan;
   package Assist renames Guikit.Accessibility.Session;
   package D renames Guikit.Draw;
   use type K.Action, K.Key, Glfw.Input.Button_State, Glfw.Input.Mouse.Button;
   use type Glfw.Size, GPU.Image_Status, GPU.Vulkan_Status, D.Text_Render_Status;
   use type Videolib.Status_Code;
   use type Videolib.Tick, Settings.Field;

   Footer : constant := 76;
   Chrome : constant := Footer + 34;
   type Button is (Open_Button, Append_Button, Queue_Button, Capture_Button, Details, Preferences, Close_Button,
                   Previous, Skip_Back, Toggle, Halt, Skip_Ahead, Following, Slow, Fast,
                   Softer, Mute_Button, Louder, Caption, Full, Scrubber);
   subtype Tile is Button range Open_Button .. Full;
   subtype Tool is Tile range Open_Button .. Close_Button;
   Button_Count : constant := Button'Pos (Button'Last) + 1;
   function Cell (B : Tile; Width : Positive) return Positive is
     (if B in Tool then Integer'Min (40, Width / 7) else Integer'Min (48, Width / 13));
   function Left (B : Tile; Width : Positive) return Natural is
     (if B in Preferences | Close_Button then Width - (7 - Button'Pos (B)) * Cell (B, Width)
      elsif B in Tool then Button'Pos (B) * Cell (B, Width)
      else (Width - 13 * Cell (B, Width)) / 2 + (Button'Pos (B) - 7) * Cell (B, Width));
   function Baseline (B : Tile; Height : Positive) return Natural is
     (if B in Tool then 2 else Height - 36);
   function Hit (X, Y : Integer; Width, Height : Positive) return Button is
   begin
      for B in Tile loop
         if X in Left (B, Width) .. Left (B, Width) + Cell (B, Width) - 1
           and then Y in Baseline (B, Height) .. Baseline (B, Height) + 29
         then
            return B;
         end if;
      end loop;
      return Scrubber;
   end Hit;
   type Prompt is (None, File_Name, Additional, Subtitle_Name, Device_Name, PNG_Name);
   type Info_Row is record
      Name : Unbounded_String;
      Kind : Action;
      Target : Videolib.Tick;
   end record;
   package Info_Rows is new Ada.Containers.Indefinite_Vectors (Positive, Info_Row);
   type Panel_Kind is (Information, Remapping, Playlist, Recents, Formats);
   type Surface is
     (Closed, Palette, Canvas, Transport, Sound, Subtitles_Menu, File_Actions, Picture, Queue_Actions,
      Queue_Row, Inspector_Row, Tab_Menu);
   package Search renames Guikit.Palette;
   package Panel renames Guikit.Command_Palette;
   function Compose (Value : String) return String is
     (if I18N.Normalization.Available then I18N.Normalization.Normalize (Value, I18N.Normalization.NFC) else Value);
   package Folding is new Guikit.Unicode_Folding (Compose);
   Line_Size : constant Positive := Guikit.Layout.Reference_Line_Height;
   type Popup_State is record
      Kind : Surface := Closed;
      Anchor_X, Anchor_Y : Natural := 0;
      Occurrence : Videolib.Tick := 0;
      Query : Unbounded_String;
      Items : Search.Item_Vectors.Vector;
      Index, First : Positive := 1;
   end record;
   type Popup_Layout is record
      X, Y, W, H, Header : Natural;
      Row_Size : Positive := 28;
      Rows_X, Rows_Width : Natural := 0;
      First, Last : Natural;
   end record;
   function Layout (P : Popup_State; Width, Height : Positive) return Popup_Layout is separate;
   type Marks is array (1 .. 1_025) of Boolean;
   type Controls is record
      First_Tab, Press_Tab, Hover_Tab, Drag_Tab, Join_Tab : Natural := 0;
      Press_X, Press_Y : Integer := 0;
      Open_Separately : Boolean := False;
      Marked : Marks := [others => False];
      Anchor, Mark_Count : Natural := 0;
      Scale : Positive := 100;
      Popup : Popup_State;
      Hover : Button := Scrubber;
      Tip : Boolean := False;
      Held : Boolean := False;
      Panel : Panel_Kind := Information;
      Assigning : Boolean := False;
      Message : Unbounded_String;
      Input : Prompt := None;
      Confirmation, Output_Path : Unbounded_String;
      Picker : Chooser.Listing;
      Scanning : Boolean := False;
      Focus : Button := Open_Button;
      Keyboard : Boolean := False;
      Dragging, Suppress_Release : Boolean := False;
      Drag_Id : Stamp;
      Target : Time;
      Preview : Previews.Result;
      Name : Unbounded_String;
      Save_Error : Videolib.Status_Code := Videolib.Ok;
      Desktop_Error : Boolean := False;
      Busy : Boolean := False;
      Rows : Info_Rows.Vector;
      Cursor : Positive := 1;
      Fullscreen, Hidden : Boolean := False;
      Editing : Boolean := False;
      Draft : Settings.Values;
      Selected : Settings.Field := Settings.Field'First;
   end record;
   type Event is record
      Wheel : Integer := 0;
      Key : K.Key := K.Unknown;
      Shift, Primary, Alt, Control, Super : Boolean := False;
      Code : Natural := 0;
      Middle_Click, Right_Click, Motion : Boolean := False;
      Click : Boolean := False;
      Pressed : Boolean := False;
      X, Y : Float := 0.0;
   end record;
   type Events is array (1 .. 128) of Event;
   type Receiver is new Drops.Receiver with record
      Pending : Files.Vector;
      Overflow : Boolean := False;
   end record;

   overriding procedure Receive (Into : in out Receiver; Dropped : Drops.Path_Vectors.Vector) is
   begin
      if Dropped.Last_Index > 1_000 then
         Into.Overflow := True;
         return;
      end if;
      Into.Pending.Clear;
      for Path of Dropped loop
         if Path'Length in 1 .. 4_096 then
            Into.Pending.Append (Path);
         end if;
      end loop;
   end Receive;

   type Window is new W.Window with record
      Queue : Events;
      Count : Natural := 0;
      Drop : aliased Receiver;
      Moved : Boolean := False;
      Mouse_X, Mouse_Y : Float := 0.0;
      Dirty : Boolean := True;
      Lost_Focus : Boolean := False;
      Focus_Time : Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Activity : Ada.Real_Time.Time := Ada.Real_Time.Clock;
   end record;
   type Handle is access all Window;
   overriding procedure Key_Changed
     (Object : not null access Window; Key : K.Key; Scancode : K.Scancode; Action : K.Action; Mods : K.Modifiers);
   overriding procedure Character_Entered (Object : not null access Window; Char : Wide_Wide_Character);
   overriding procedure Mouse_Button_Changed
     (Object : not null access Window; Button : Glfw.Input.Mouse.Button;
      State : Glfw.Input.Button_State; Mods : K.Modifiers);
   overriding procedure Mouse_Scrolled (Object : not null access Window; X, Y : Glfw.Input.Mouse.Scroll_Offset);
   overriding procedure Refresh (Object : not null access Window);
   overriding procedure Focus_Changed (Object : not null access Window; Focused : Boolean);
   overriding procedure Mouse_Position_Changed
     (Object : not null access Window; X, Y : Glfw.Input.Mouse.Coordinate);

   procedure Push (Object : not null access Window; Item : Event) is
   begin
      Object.Activity := Ada.Real_Time.Clock;
      if Object.Count < Object.Queue'Last then
         Object.Count := Object.Count + 1;
         Object.Queue (Object.Count) := Item;
      end if;
      Object.Dirty := True;
   end Push;

   overriding procedure Key_Changed
     (Object : not null access Window; Key : K.Key; Scancode : K.Scancode; Action : K.Action; Mods : K.Modifiers)
   is
      pragma Unreferenced (Scancode);
   begin
      if Action = K.Press or else (Action = K.Repeat and Key in K.Left | K.Right | K.Backspace) then
         Push (Object, (Key => Key, Shift => Mods.Shift, Primary => Mods.Control or Mods.Super,
                        Alt => Mods.Alt, Control => Mods.Control, Super => Mods.Super, others => <>));
      end if;
   end Key_Changed;

   overriding procedure Character_Entered (Object : not null access Window; Char : Wide_Wide_Character) is
   begin
      Push (Object, (Code => Wide_Wide_Character'Pos (Char), others => <>));
   end Character_Entered;

   overriding procedure Mouse_Button_Changed
     (Object : not null access Window; Button : Glfw.Input.Mouse.Button;
      State : Glfw.Input.Button_State; Mods : K.Modifiers)
   is
      X, Y : Glfw.Input.Mouse.Coordinate;
   begin
      if Button = Glfw.Input.Mouse.Left_Button or else
        (Button in Glfw.Input.Mouse.Right_Button | Glfw.Input.Mouse.Middle_Button
         and State = Glfw.Input.Pressed)
      then
         Object.Get_Cursor_Pos (X, Y);
         Push (Object, (Click => True, Primary => Mods.Control or Mods.Super, Shift => Mods.Shift,
                        Middle_Click => Button = Glfw.Input.Mouse.Middle_Button,
                        Right_Click => Button = Glfw.Input.Mouse.Right_Button,
                        Pressed => State = Glfw.Input.Pressed,
                        X => Float (X), Y => Float (Y), others => <>));
      end if;
   end Mouse_Button_Changed;

   overriding procedure Focus_Changed (Object : not null access Window; Focused : Boolean) is
   begin
      if not Focused then
         Object.Lost_Focus := True;
      else
         Object.Focus_Time := Ada.Real_Time.Clock;
      end if;
      Object.Activity := Ada.Real_Time.Clock;
      Object.Dirty := True;
   end Focus_Changed;

   overriding procedure Mouse_Position_Changed
     (Object : not null access Window; X, Y : Glfw.Input.Mouse.Coordinate)
   is
   begin
      Object.Moved := True;
      Object.Mouse_X := Float (X);
      Object.Mouse_Y := Float (Y);
      Object.Activity := Ada.Real_Time.Clock;
   end Mouse_Position_Changed;

   overriding procedure Mouse_Scrolled (Object : not null access Window; X, Y : Glfw.Input.Mouse.Scroll_Offset) is
      pragma Unreferenced (X);
      A, B : Glfw.Input.Mouse.Coordinate;
   begin
      Object.Get_Cursor_Pos (A, B);
      if Float (Y) /= 0.0 then
         Push (Object, (Wheel => (if Float (Y) < 0.0 then 3 else -3),
                        X => Float (A), Y => Float (B), others => <>));
      end if;
   end Mouse_Scrolled;

   overriding procedure Refresh (Object : not null access Window) is
   begin
      Object.Dirty := True;
   end Refresh;

   function Init (Font : in out Guikit.Text.Renderer) return Boolean is
      Path : constant String := Guikit.Fonts.Default_Font_Path;
   begin
      return Guikit.Text.Initialize
        (Font, Path, Guikit.Fonts.Fallback_Font_Paths (Path),
         Options => (Mode => Textrender.Enhanced, others => <>)) = D.Text_Render_Success;
   end Init;

   function Clock_Text (T : Time) return String is
      Seconds : constant Long_Long_Integer := Long_Long_Integer'Max (0, Long_Long_Integer (T.Value)) / 1_000_000_000;
      function Pair (N : Long_Long_Integer) return String is
        (Character'Val (48 + N / 10) & Character'Val (48 + N mod 10));
   begin
      return (if T.Known then Long_Long_Integer'Image (Seconds / 3600) & ":" &
                Pair (Seconds / 60 mod 60) & ":" & Pair (Seconds mod 60) else " --:--");
   end Clock_Text;

   function Device_Label (S : Snapshot; UI : Controls) return String is
     (if not S.Audible then Text ("sink.clear")
      elsif not Settings.Valid_Output (To_String (UI.Name)) then Text ("sink.invalid")
      elsif Settings.Output_Id (S.Prefs) = "" then Text ("sink.default")
      else Settings.Output_Id (S.Prefs));

   function Status_Line (S : Snapshot; UI : Controls) return String is
      Remaining : constant Boolean := Settings.Get (S.Prefs, Settings.Remaining) = 1 and then
        S.Length.Known and then S.Position.Known and then S.Position.Value in 0 .. S.Length.Value;
   begin
      if UI.Save_Error /= Videolib.Ok then
         return Diagnostic (UI.Save_Error);
      elsif UI.Desktop_Error then
         return Text ("taskbar.error");
      elsif UI.Busy then
         return Text ("busy");
      elsif S.Silent_Prompt then
         return Text ("audio.error");
      elsif S.Error /= Videolib.Ok then
         return Diagnostic (S.Error);
      elsif UI.Input in File_Name | Additional then
         return Text ("picker.multiple");
      elsif S.Cue_Clipped and S.Captions then
         return Text ("cue.clipped");
      elsif S.Exporting then
         return Text ("exporting");
      end if;
      return Clock_Text (S.Position) &
        (if Remaining then "  -" & Clock_Text ((True, S.Length.Value - S.Position.Value))
         else " /" & Clock_Text (S.Length)) &
        (if S.Requested.Known then "   >" & Clock_Text (S.Requested) else "") &
        "    " & Text ("state." & S.State'Image) & "   " & Settings.Rate_Text (S.Speed) & "    " &
        (if S.Has_Audio then Text ("volume") & (if S.Muted then " 0" else S.Volume'Image) & "%  " else "") &
        Text (if S.Audible then "sound" elsif S.Has_Audio then "pending" else "silent") &
        "    " & Text ("repeat." & S.Mode'Image) & (if S.Remember then "    " & Text ("remember") else "");
   end Status_Line;

   function Panel_Title (UI : Controls; Width : Positive) return String is
     ((case UI.Panel is
          when Remapping => (if Length (UI.Message) > 0 then To_String (UI.Message)
                             else Text (if Width < 880 then "shortcuts.button" else "shortcut.edit")),
          when Formats => Text ("title") & " " & Movies.Version & "   " & Text ("formats"),
          when Recents => Text ("shortcut.recent"),
          when Playlist => Text ("queue.edit"),
          when Information => Text ("inspect")) & UI.Cursor'Image & " /" & UI.Rows.Last_Index'Image);

   --  Reserve space for visible controls when they could cover subtitles.
   --  Use the same geometry throughout a caption track to avoid jumps at cue boundaries.
   function Overlay_Controls (S : Snapshot; UI : Controls) return Boolean is
     (UI.Fullscreen and (UI.Hidden or not S.Captions));

   Tab_Height : constant := 28;
   function Show_Tabs (UI : Controls) return Boolean is
     (not UI.Fullscreen and not UI.Hidden and UI.Input = None and UI.Rows.Is_Empty
      and not UI.Editing and not UI.Dragging and Length (UI.Confirmation) = 0);
   type Strip_Layout is record
      First, Last, Size : Positive;
      Left, Plus : Natural;
   end record;
   function Strip_At (S : Snapshot; UI : Controls; Width : Positive) return Strip_Layout is
      Edge : constant Natural := (if S.Tabs.Count > (Width - 32) / 114 then 28 else 0);
      Space : constant Positive := Width - 32 - 2 * Edge;
      Count : constant Positive := Positive'Min (S.Tabs.Count, Positive'Max (1, Space / 114));
      First : constant Positive := Positive'Min
        (S.Tabs.Count - Count + 1, (if UI.First_Tab /= 0 then UI.First_Tab
                                    else Integer'Max (1, S.Tabs.Active - Count + 1)));
      Size : constant Positive := Positive'Min (212, Space / Count);
   begin
      return (First, First + Count - 1, Size, Edge, Edge + Size * Count);
   end Strip_At;
   function Tab_Title (S : Snapshot; I : Positive) return String is
     (if Length (S.Tabs.Names (I)) = 0 then Text ("tab.empty")
      else Ada.Directories.Simple_Name (To_String (S.Tabs.Names (I))));
   function Tab_At (L : Strip_Layout; X : Integer) return Natural is
     (if X in L.Left .. L.Plus - 1 then L.First + (X - L.Left) / L.Size else 0);
   function Tab_Close (L : Strip_Layout; X : Integer) return Boolean is
     ((X - L.Left) mod L.Size >= L.Size - 24);

   function Can_Run (S : Snapshot; Item : Settings.Shortcut) return Boolean is separate;
   function Keys (B : Button) return K.Key is
     (case B is
         when Open_Button => K.O, when Append_Button => K.A, when Queue_Button => K.V,
         when Capture_Button => K.P, when Details => K.I, when Preferences => K.F2,
         when Close_Button => K.W, when Previous => K.B, when Toggle => K.Space, when Halt => K.X,
         when Following => K.N, when Caption => K.S, when Full => K.F, when Skip_Back => K.Left,
         when Skip_Ahead => K.Right, when Slow => K.Left_Bracket, when Fast => K.Right_Bracket,
         when Softer => K.Minus, when Louder => K.Equal, when Mute_Button => K.M, when Scrubber => K.Unknown);
   function Allowed (S : Snapshot; Key : K.Key) return Boolean is
   begin
      for C in Settings.Shortcut loop
         if Settings.Command_Keys (C) = Key then
            return Can_Run (S, C);
         end if;
      end loop;
      return Key in K.F1 .. K.F3 | K.F12;
   end Allowed;
   function Available (B : Button; S : Snapshot) return Boolean is
     (if B = Scrubber then S.Length.Known and then S.Length.Value > 0 and then
        Enabled (S, (Kind => Seek_To, Source => S.Id, others => <>))
      else Allowed (S, Keys (B)));
   function Label (B : Tile; S : Snapshot) return String is
   begin
      case B is
         when Toggle => return Text (if S.State = Playing then "pause" else "play");
         when Mute_Button => return Text (if S.Muted then "unmute" else "mute");
         when Preferences => return Text ("settings.button");
         when others =>
            for C in Settings.Shortcut loop
               if Settings.Command_Keys (C) = Keys (B) then
                  return Settings.Caption (C);
               end if;
            end loop;
            raise Program_Error;
      end case;
   end Label;

   function Hint (B : Tile; S : Snapshot) return String is
   begin
      for C in Settings.Shortcut loop
         if Settings.Command_Keys (C) = Keys (B) then
            return Settings.Binding (S.Prefs, C);
         end if;
      end loop;
      raise Program_Error;
   end Hint;

   function Selectable (S : Snapshot; P : Popup_State; I : Positive) return Boolean is
     (if P.Kind in Queue_Row | Inspector_Row | Tab_Menu then P.Items (I).Enabled
      else Allowed (S, K.Key'Val (P.Items (I).Id)));

   type Palette_Frame is record
      Boxes : D.Rectangle_Command_Vectors.Vector;
      Labels : D.Text_Command_Vectors.Vector;
      Nodes : D.Accessibility_Node_Vectors.Vector;
   end record;
   function Build_Palette (S : Snapshot; P : Popup_State; Width, Height : Positive) return Palette_Frame is separate;
   procedure Populate (P : in out Popup_State; S : Snapshot) is separate;
   function Dialog (UI : Controls) return Boolean is
     (UI.Editing or (UI.Panel = Remapping and not UI.Rows.Is_Empty));
   function Dialog_Key (UI : Controls; Index : Natural) return K.Key is
     (case Index is
         when 0 => K.Home, when 1 => K.Escape, when others => (if UI.Editing then K.Enter else K.F3));
   function Row_Start (UI : Controls; H : Positive) return Natural is
     (Integer'Max (0, Settings.Field'Pos (UI.Selected) - Integer'Max (1, H / 28) + 1));

   procedure Shortcuts (UI : in out Controls; Mode : Panel_Kind) is separate;

   procedure Show_Formats (UI : in out Controls) is
   begin
      UI.Rows.Clear;
      UI.Panel := Formats;
      UI.Cursor := 1;
      for Container in Videolib.Container_Kind loop
         for Codec in Videolib.Codec_Id loop
            if Videolib.Capabilities.Is_Supported (Container, Codec) then
               UI.Rows.Append (Info_Row'
                 (To_Unbounded_String (Container'Image & "   /   " & Codec'Image), Quit, 0));
            end if;
         end loop;
      end loop;
   end Show_Formats;

   procedure Inspect (S : Snapshot; UI : in out Controls) is separate;

   function Top (UI : Controls; H : Positive) return Positive is
     (Integer'Max (1, UI.Cursor - H / 28 + 1));

   function First_Row (UI : Controls; H : Positive) return Positive is
     (Integer'Max (1, UI.Picker.Selected - Integer'Max (0, (H - 80) / 26)));

   function Nodes (S : Snapshot; UI : Controls; Width, Height : Positive; Behind : Boolean := False)
                   return D.Accessibility_Node_Vectors.Vector is separate;

   function Draw (Model : View; UI : Controls; Width, Height : Positive;
                  Font : in out Guikit.Text.Renderer) return GPU.Submission_Batch
   is separate;


   function Session
     (Paths : Files.Vector; Hold, Live, Allow_Resume, Headless : Boolean; Frames : Natural := 0;
      Incoming : String := ""; Sandbox : String := "")
      return Outcome is separate;

   function Measure (Path : String; Frames : Positive) return Outcome is
      Paths : Files.Vector;
   begin
      Paths.Append (Path);
      return Session (Paths, True, True, False, False, Frames);
   end Measure;

   function Probe (Path : String) return Outcome is
      Paths : Files.Vector;
   begin
      Paths.Append (Path);
      return Session (Paths, Hold => True, Live => False, Allow_Resume => False, Headless => True);
   end Probe;

   function Run (Paths : Files.Vector; Hold, Live, Allow_Resume : Boolean;
                 Incoming : String := "") return Outcome is
      use type Hostkit.Fs.Delete_Tree_Outcome;
   begin
      if not Live then
         return Session (Paths, Hold, False, Allow_Resume, Headless => False, Incoming => Incoming);
      end if;
      declare
         Sandbox : constant String := Hostkit.Fs.Create_Temporary_Directory ("movies-live");
         Result : Outcome;
      begin
         if Sandbox = "" then
            return Fail;
         end if;
         Result := Session (Paths, Hold, True, Allow_Resume, Headless => False, Sandbox => Sandbox);
         return (if Hostkit.Fs.Delete_Tree_No_Follow (Sandbox) = Hostkit.Fs.Tree_Deleted then Result else Fail);
      end;
   end Run;
end Movies.GUI;
