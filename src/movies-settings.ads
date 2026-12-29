--  @summary
--  Validated user preferences and keyboard bindings.

private with Ada.Strings.Unbounded;
with Glfw.Input.Keys;

package Movies.Settings is
   --  Edit a copy of Values and submit the validated draft through the controller to persist it.
   --  Stored_Field covers numeric preferences. Recording consent and the one-time clear request travel
   --  separately. Switches use zero and one. Shortcut bindings pair a physical key with a modifier mask.

   --  Persisted option index.
   --  @enum Theme Interface color scheme index, 0 to 2.
   --  @enum Zoom Fit (0), integer magnification (1 to 4) or cropped fill (5).
   --  @enum Backdrop Canvas color index, 0 to 2.
   --  @enum Font Caption typeface index, 0 to 3.
   --  @enum Size Caption size from 50 to 250 percent.
   --  @enum Ink Caption foreground index, 0 to 3.
   --  @enum Box Caption background index, 0 to 2.
   --  @enum Delay_Ms Cue offset from -10,000 to 10,000 milliseconds.
   --  @enum Seek_Seconds Relative seek increment from 1 to 600 seconds.
   --  @enum Recent_Limit Maximum visible recent paths, 1 to 50.
   --  @enum Remaining Show time remaining.
   --  @enum Resume_Enabled Remember viewing positions.
   --  @enum Hide_Seconds Fullscreen controls timeout from 0 to 60 seconds.
   --  @enum Audio_Language Preferred sound language.
   --  @enum Text_Language Preferred caption language.
   --  @enum Auto_Captions Enable embedded text at startup.
   --  @enum Capture_Captions Include displayed captions in PNG output.
   --  @enum Autoplay Start on open.
   --  @enum Default_Repeat Repeat policy index, 0 to 2.
   --  @enum Retention_Days Maximum history age from 0 to 365 days.
   --  @enum Interface_Scale Requested UI zoom from 100 to 200 percent.
   --  @enum Locale System (0) or an explicit interface language in Language order.
   --  @enum Default_Speed Index in the supported speed table.
   --  @enum Default_Rotation Clockwise quarter turns on open, 0 to 3.
   --  @enum Balance Stereo balance from -100 to 100.
   --  @enum Audio_Delay Sound delay from -500 to 500 media milliseconds.
   --  @enum Preserve_Pitch Preserve pitch on speed changes.
   --  @enum Frame_Mib Decoded pixel limit in units of 1,048,576 pixels, from 1 to 8.
   --  @enum Subtitle_Kib Subtitle input limit from 64 to 4,096 KiB.
   --  @enum Queue_Frames Decoded queue limit from 1 to 32 frames.
   --  @enum Drop_Late Skip late pictures to catch up with audio.
   --  @enum Icon_Theme Basic or high-contrast toolbar artwork.
   --  @enum Restore_Tabs Restore queues when starting without files and history is enabled.
   --  @enum Record_History Consent draft, committed to the remember preference.
   --  @enum Clear_On_Save One-time deletion request, discarded on cancel.
   type Field is
     (Theme, Zoom, Backdrop, Font, Size, Ink, Box, Delay_Ms, Seek_Seconds, Recent_Limit, Remaining, Resume_Enabled,
      Hide_Seconds, Audio_Language, Text_Language, Auto_Captions, Capture_Captions, Autoplay, Default_Repeat,
      Retention_Days, Interface_Scale, Locale, Default_Speed, Default_Rotation, Balance, Audio_Delay,
      Preserve_Pitch, Frame_Mib, Subtitle_Kib, Queue_Frames, Drop_Late, Icon_Theme, Restore_Tabs,
      Record_History, Clear_On_Save);
   --  Numeric options serialized in the settings document.
   subtype Stored_Field is Field range Theme .. Restore_Tabs;
   --  Choose between a toggle and a multi-value setting control.
   --  @param Key Settings row.
   --  @return True for binary switch controls.
   function Is_Switch (Key : Field) return Boolean is
     (Key in Resume_Enabled | Auto_Captions | Capture_Captions | Autoplay | Preserve_Pitch | Drop_Late |
        Restore_Tabs | Record_History | Clear_On_Save);
   --  Selectable playback speeds in quarters.
   Speeds : constant array (1 .. 8) of Positive := [1, 2, 3, 4, 5, 6, 8, 16];
   --  Format a playback speed.
   --  @param Quarters Playback rate in quarter units.
   --  @return Short multiplier.
   --  @exception Constraint_Error Quarters is absent from Speeds.
   function Rate_Text (Quarters : Positive) return String;
   --  Physical key codes shared with the window event handlers.
   package Keys renames Glfw.Input.Keys;
   --  Interface and track languages in persisted order. Append new languages at the end.
   --  @enum Automatic Use source defaults.
   --  @enum English Prefer English.
   --  @enum Danish Prefer Danish.
   --  @enum German Prefer German.
   --  @enum Arabic Prefer Arabic.
   --  @enum Spanish Prefer Spanish.
   --  @enum Persian Prefer Persian.
   --  @enum Finnish Prefer Finnish.
   --  @enum French Prefer French.
   --  @enum Hebrew Prefer Hebrew.
   --  @enum Italian Prefer Italian.
   --  @enum Norwegian Prefer Norwegian Bokmal.
   --  @enum Dutch Prefer Dutch.
   --  @enum Portuguese Prefer Portuguese.
   --  @enum Swedish Prefer Swedish.
   --  @enum Urdu Prefer Urdu.
   --  @enum Yiddish Prefer Yiddish.
   type Language is
     (Automatic, English, Danish, German, Arabic, Spanish, Persian, Finnish, French,
      Hebrew, Italian, Norwegian, Dutch, Portuguese, Swedish, Urdu, Yiddish);
   --  Return the catalogue tag for a language.
   --  @param Value Explicit language or Automatic.
   --  @return Two-letter code or an empty string for Automatic.
   function Language_Code (Value : Language) return String;
   --  Display the language in the selected interface locale.
   --  @param Value Language or automatic selection.
   --  @return Localized preference label.
   function Language_Name (Value : Language) return String;
   --  Normalize a track language tag.
   --  @param Tag ISO 639 or BCP 47 track language.
   --  @return Supported base language, or Automatic when unknown.
   function Identify (Tag : String) return Language;
   --  Configurable keyboard commands.
   --  @enum Open_File Browse for local video.
   --  @enum Add_File Append a file.
   --  @enum Recent Browse recent paths.
   --  @enum Close_File Unload current item.
   --  @enum Capture Save a screenshot.
   --  @enum Exit_App Quit the window.
   --  @enum Toggle Play or pause.
   --  @enum Halt Stop playback.
   --  @enum Previous Open preceding item.
   --  @enum Following Open following item.
   --  @enum Back Seek backward.
   --  @enum Forward Seek forward.
   --  @enum Beginning Return to the beginning.
   --  @enum Step_Back Step backward.
   --  @enum Step_Next Step forward.
   --  @enum Slower Reduce playback rate.
   --  @enum Faster Increase playback rate.
   --  @enum Repeat_Mode Cycle repeat behavior.
   --  @enum Video_Track Select another video track.
   --  @enum Zoom_Mode Cycle display scale.
   --  @enum Turn Rotate clockwise.
   --  @enum Fullscreen Toggle fullscreen.
   --  @enum Audio_Track Select another sound track.
   --  @enum Output Choose output device.
   --  @enum Mute Toggle mute.
   --  @enum Quieter Reduce gain.
   --  @enum Louder Increase gain.
   --  @enum Captions Toggle caption visibility.
   --  @enum Text_Track Select another caption track.
   --  @enum Load_Text Load an external subtitle file.
   --  @enum Inspector Show file details.
   --  @enum Queue Show the playlist.
   --  @enum Earlier Move item up.
   --  @enum Later Move item down.
   --  @enum Remove Remove an item.
   --  @enum Theme_Mode Change interface colors.
   --  @enum History Toggle viewing history.
   --  @enum Erase Clear saved positions.
   --  @enum Settings_Panel Edit player preferences.
   --  @enum Create_Tab Add an empty movie tab.
   --  @enum Restore_Tab Reopen the last closed tab.
   --  @enum Tab_Next Switch to the following tab.
   --  @enum Tab_Previous Switch to the preceding tab.
   --  @enum Other_Tabs Close all except the current tab.
   --  @enum Right_Tabs Close tabs following the current tab.
   --  @enum Detach_Tab Move the current tab to a new window.
   --  @enum Open_New Browse for a movie in a new tab.
   type Shortcut is
     (Open_File, Add_File, Recent, Close_File, Capture, Exit_App,
      Toggle, Halt, Previous, Following, Back, Forward,
      Beginning, Step_Back, Step_Next, Slower, Faster, Repeat_Mode,
      Video_Track, Zoom_Mode, Turn, Fullscreen, Audio_Track, Output,
      Mute, Quieter, Louder, Captions, Text_Track, Load_Text,
      Inspector, Queue, Earlier, Later, Remove, Theme_Mode,
      History, Erase, Settings_Panel, Create_Tab, Restore_Tab, Tab_Next, Tab_Previous,
      Other_Tabs, Right_Tabs, Detach_Tab, Open_New);
   --  Physical keys indexed by command.
   type Bindings is array (Shortcut) of Keys.Key;
   --  Unique internal dispatch keys shared by toolbar, palette and keyboard commands.
   Command_Keys : constant Bindings :=
     [Open_File => Keys.O,
      Add_File => Keys.A,
      Recent => Keys.J,
      Close_File => Keys.W,
      Capture => Keys.P,
      Exit_App => Keys.Q,
      Toggle => Keys.Space,
      Halt => Keys.X,
      Previous => Keys.B,
      Following => Keys.N,
      Back => Keys.Left,
      Forward => Keys.Right,
      Beginning => Keys.Home,
      Step_Back => Keys.Comma,
      Step_Next => Keys.Period,
      Slower => Keys.Left_Bracket,
      Faster => Keys.Right_Bracket,
      Repeat_Mode => Keys.R,
      Video_Track => Keys.Y,
      Zoom_Mode => Keys.Z,
      Turn => Keys.G,
      Fullscreen => Keys.F,
      Audio_Track => Keys.U,
      Output => Keys.D,
      Mute => Keys.M,
      Quieter => Keys.Minus,
      Louder => Keys.Equal,
      Captions => Keys.S,
      Text_Track => Keys.K,
      Load_Text => Keys.L,
      Inspector => Keys.I,
      Queue => Keys.V,
      Earlier => Keys.Up,
      Later => Keys.Down,
      Remove => Keys.Delete,
      Theme_Mode => Keys.T,
      History => Keys.H,
      Erase => Keys.C,
      Settings_Panel => Keys.F2,
      Create_Tab => Keys.F13, Restore_Tab => Keys.F14, Tab_Next => Keys.F15, Tab_Previous => Keys.F16,
      Other_Tabs => Keys.F17, Right_Tabs => Keys.F18, Detach_Tab => Keys.F19, Open_New => Keys.F20];
   --  Initial physical keys for a new profile.
   Defaults : constant Bindings :=
     [Command_Keys with delta Theme_Mode => Keys.F7, Inspector => Keys.Key_4,
      Fullscreen => Keys.F11, Settings_Panel => Keys.Comma, Create_Tab | Restore_Tab => Keys.T,
      Tab_Next | Tab_Previous => Keys.Tab, Other_Tabs => Keys.W, Right_Tabs => Keys.R,
      Detach_Tab => Keys.N, Open_New => Keys.O];
   --  Last windowed dimensions.
   --  @field Width Logical width.
   --  @field Height Logical height.
   type Window_Size is record
      Width : Positive range 320 .. 7_680 := 960;
      Height : Positive range 240 .. 4_320 := 600;
   end record;
   --  Validated options and key assignments.
   type Values is private;
   --  Read saved window dimensions.
   --  @param Item Current options.
   --  @return Windowed dimensions in logical screen coordinates.
   function Geometry (Item : Values) return Window_Size;
   --  Remember a windowed size.
   --  @param Item Current options.
   --  @param Size Last usable windowed dimensions.
   procedure Resize (Item : in out Values; Size : Window_Size);
   --  Validate an output name before persistence.
   --  @param Name Up to 255 ASCII letters, digits, dots, underscores or hyphens. Empty selects the default.
   --  @return True for an empty name or a bounded audio output identifier.
   function Valid_Output (Name : String) return Boolean;
   --  Read preferred device name.
   --  @param Item Current options.
   --  @return Preferred sink, empty for system default.
   function Output_Id (Item : Values) return String;
   --  Store the selected device.
   --  @param Item Current options.
   --  @param Name Output identifier to copy, or empty to clear the selection.
   --  @exception Constraint_Error Valid_Output rejects Name. The previous selection is preserved.
   procedure Set_Output (Item : in out Values; Name : String);
   --  Read shortcut assignments.
   --  @param Item Current options.
   --  @return Key assignments in command order.
   function Mapping (Item : Values) return Bindings;
   --  Modifier bits for Ctrl (1), Shift (2), Alt (4) and Super (8).
   subtype Modifiers is Natural range 0 .. 15;
   --  One mask per shortcut.
   type Masks is array (Shortcut) of Modifiers;
   --  Files uses Control for the settings pane, information pane and close command.
   Default_Masks : constant Masks :=
     [Settings_Panel | Inspector | Close_File | Create_Tab | Tab_Next => 1,
      Tab_Previous | Restore_Tab | Open_New | Detach_Tab => 3, Other_Tabs | Right_Tabs => 5, others => 0];
   --  Read shortcut modifiers.
   --  @param Item Current options.
   --  @return Modifier masks in command order.
   function Chords (Item : Values) return Masks;
   --  Format a binding for the settings file and command list.
   --  @param Item Current options.
   --  @param Command Shortcut identifier.
   --  @return Canonical chord string.
   function Binding (Item : Values; Command : Shortcut) return String;
   --  Parse one stored chord.
   --  @param Value Canonical chord.
   --  @param Key Physical key.
   --  @param Mods Modifier mask.
   --  @exception Constraint_Error The suffix after Ctrl+, Shift+, Alt+ and Super+ is not a recognized key.
   procedure Parse (Value : String; Key : out Keys.Key; Mods : out Modifiers);
   --  Validate and replace the entire shortcut map.
   --  @param Item Draft options, unchanged on invalid or duplicate bindings.
   --  @param Map Complete assignments, indexed by shortcut.
   --  @param Mods Modifier masks for the complete map.
   --  @exception Constraint_Error A chord is reserved, unsupported or assigned twice.
   procedure Bind (Item : in out Values; Map : Bindings; Mods : Masks := Default_Masks);
   --  Check whether a physical key is assignable.
   --  @param Key Physical key.
   --  @param Mods Chord modifiers.
   --  @return True for an assignable key and modifier combination.
   function Allowed (Key : Keys.Key; Mods : Modifiers := 0) return Boolean;
   --  Translate an assigned chord into its internal dispatch key.
   --  @param Item Active options.
   --  @param Key Physical key.
   --  @param Mods Chord modifiers.
   --  @return Canonical command key or Unknown for an unbound key.
   function Resolve (Item : Values; Key : Keys.Key; Mods : Modifiers := 0) return Keys.Key;
   --  Look up the label for a command.
   --  @param Command Shortcut identifier.
   --  @return Localized action name.
   function Caption (Command : Shortcut) return String;
   --  Read a numeric setting.
   --  @param Item Validated choices.
   --  @param Key Setting to inspect.
   --  @return Integer representation in the settings document.
   function Get (Item : Values; Key : Field) return Integer;
   --  Assign a validated value.
   --  @param Item Choices to update. Unchanged on a range error.
   --  @param Key Setting to replace.
   --  @param Value Integer within the limits of Key.
   --  @exception Constraint_Error Value is outside the permitted range for Key.
   procedure Set (Item : in out Values; Key : Field; Value : Integer);
   --  Step to an adjacent value. Cyclic choices wrap and bounded controls stop at their limits.
   --  @param Item Draft choices.
   --  @param Key Selected row.
   --  @param Forward Increase or cycle forward when true.
   procedure Change (Item : in out Values; Key : Field; Forward : Boolean);
   --  Build a row for the settings panel.
   --  @param Item Current draft.
   --  @param Key Selected row.
   --  @return Localized label and value.
   function Label (Item : Values; Key : Field) return String;
private
   type Numbers is array (Field) of Integer;
   type Values is record
      Window : Window_Size;
      Sink : Ada.Strings.Unbounded.Unbounded_String;
      Map : Bindings := Defaults;
      Mod_Map : Masks := Default_Masks;
      Data : Numbers := [Size | Interface_Scale => 100, Seek_Seconds => 5, Recent_Limit => 50,
                         Resume_Enabled | Autoplay | Preserve_Pitch | Drop_Late => 1,
                         Hide_Seconds => 3, Queue_Frames => 32,
                         Default_Speed => 4, Frame_Mib => 8, Subtitle_Kib => 4_096, others => 0];
   end record;
end Movies.Settings;
