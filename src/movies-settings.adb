with Ada.Characters.Handling;
with Movies.Localization; use Movies.Localization;

package body Movies.Settings is
   use type Keys.Key;
   function Geometry (Item : Values) return Window_Size is (Item.Window);
   procedure Resize (Item : in out Values; Size : Window_Size) is
   begin
      Item.Window := Size;
   end Resize;

   function Valid_Output (Name : String) return Boolean is
     (Name'Length <= 255 and then
        (for all C of Name => C in 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '_' | '-' | '.'));

   function Output_Id (Item : Values) return String is (Ada.Strings.Unbounded.To_String (Item.Sink));

   procedure Set_Output (Item : in out Values; Name : String) is
   begin
      if not Valid_Output (Name) then
         raise Constraint_Error;
      end if;
      Item.Sink := Ada.Strings.Unbounded.To_Unbounded_String (Name);
   end Set_Output;

   function Mapping (Item : Values) return Bindings is (Item.Map);

   function Chords (Item : Values) return Masks is (Item.Mod_Map);
   function Binding (Item : Values; Command : Shortcut) return String is
      M : constant Modifiers := Item.Mod_Map (Command);
   begin
      return (if M mod 2 = 1 then "Ctrl+" else "") & (if M / 2 mod 2 = 1 then "Shift+" else "") &
        (if M / 4 mod 2 = 1 then "Alt+" else "") & (if M >= 8 then "Super+" else "") &
        (case Item.Map (Command) is
            when Keys.Key_0 .. Keys.Key_9 => "" & Character'Val
              (Character'Pos ('0') + Keys.Key'Pos (Item.Map (Command)) - Keys.Key'Pos (Keys.Key_0)),
            when Keys.Comma => ",",
            when others => Item.Map (Command)'Image);
   end Binding;
   procedure Parse (Value : String; Key : out Keys.Key; Mods : out Modifiers) is
      I : Positive := Value'First;
      procedure Take (Name : String; Flag : Modifiers) is
      begin
         if I + Name'Length <= Value'Last and then Value (I .. I + Name'Length - 1) = Name then
            Mods := Mods + Flag;
            I := I + Name'Length;
         end if;
      end Take;
   begin
      Mods := 0;
      Take ("Ctrl+", 1);
      Take ("Shift+", 2);
      Take ("Alt+", 4);
      Take ("Super+", 8);
      if I = Value'Last and then Value (I) in '0' .. '9' then
         Key := Keys.Key'Val (Keys.Key'Pos (Keys.Key_0) + Character'Pos (Value (I)) - Character'Pos ('0'));
      elsif I = Value'Last and then Value (I) = ',' then
         Key := Keys.Comma;
      else
         Key := Keys.Key'Value (Value (I .. Value'Last));
      end if;
   end Parse;

   function Allowed (Key : Keys.Key; Mods : Modifiers := 0) return Boolean is
     ((Key in Keys.Space .. Keys.Grave_Accent | Keys.Delete .. Keys.Key_End | Keys.F2 | Keys.F4 .. Keys.F12
       or (Key = Keys.Tab and Mods not in 0 | 2))
      and then not (Key = Keys.F10 and Mods / 2 mod 2 = 1)
      and then not (Key in Keys.Left | Keys.Right and Mods in 1 | 2 | 8)
      and then not (Key in Keys.Page_Up | Keys.Page_Down and Mods in 1 | 8)
      and then not (Key in Keys.P | Keys.S and Mods in 1 | 3 | 8 | 10));

   procedure Bind (Item : in out Values; Map : Bindings; Mods : Masks := Default_Masks) is
      Seen : array (Keys.Key, Modifiers) of Boolean := [others => [others => False]];
   begin
      for C in Shortcut loop
         if not Allowed (Map (C), Mods (C)) or else Seen (Map (C), Mods (C)) then
            raise Constraint_Error;
         end if;
         Seen (Map (C), Mods (C)) := True;
      end loop;
      Item.Map := Map;
      Item.Mod_Map := Mods;
   end Bind;

   function Resolve (Item : Values; Key : Keys.Key; Mods : Modifiers := 0) return Keys.Key is
   begin
      for Command in Shortcut loop
         if Key = Item.Map (Command) and Mods = Item.Mod_Map (Command) then
            return Command_Keys (Command);
         end if;
      end loop;
      return Keys.Unknown;
   end Resolve;

   function Caption (Command : Shortcut) return String is
     (if Command = Settings_Panel then Text ("settings.button")
      else Text ("shortcut." & Ada.Characters.Handling.To_Lower (Command'Image)));

   function Language_Code (Value : Language) return String is
     (case Value is
         when Automatic => "",
         when English => "en",
         when Danish => "da",
         when German => "de",
         when Arabic => "ar",
         when Spanish => "es",
         when Persian => "fa",
         when Finnish => "fi",
         when French => "fr",
         when Hebrew => "he",
         when Italian => "it",
         when Norwegian => "nb",
         when Dutch => "nl",
         when Portuguese => "pt",
         when Swedish => "sv",
         when Urdu => "ur",
         when Yiddish => "yi");

   function Language_Name (Value : Language) return String is
     (Text ("pref." & Ada.Characters.Handling.To_Lower (Value'Image)));

   function Identify (Tag : String) return Language is
      Name : String (1 .. 3) := [others => ' '];
      N : Natural := 0;
   begin
      for C of Tag loop
         exit when C = '-' or C = '_';
         if N = 3 or C not in 'A' .. 'Z' | 'a' .. 'z' then
            return Automatic;
         end if;
         N := N + 1;
         Name (N) := Ada.Characters.Handling.To_Lower (C);
      end loop;
      if N = 2 then
         for Value in English .. Language'Last loop
            if Language_Code (Value) = Name (1 .. 2) then
               return Value;
            end if;
         end loop;
      end if;
      return (if Name = "eng" then English
              elsif Name = "dan" then Danish
              elsif Name in "deu" | "ger" then German
              elsif Name = "ara" then Arabic
              elsif Name = "spa" then Spanish
              elsif Name in "fas" | "per" then Persian
              elsif Name = "fin" then Finnish
              elsif Name in "fra" | "fre" then French
              elsif Name in "heb" | "iw " then Hebrew
              elsif Name = "ita" then Italian
              elsif Name in "nob" | "nor" | "no " then Norwegian
              elsif Name in "nld" | "dut" then Dutch
              elsif Name = "por" then Portuguese
              elsif Name = "swe" then Swedish
              elsif Name = "urd" then Urdu
              elsif Name in "yid" | "ji " then Yiddish
              else Automatic);
   end Identify;

   function Rate_Text (Quarters : Positive) return String is
     ((case Quarters is
          when 1 => "0.25", when 2 => "0.5", when 3 => "0.75", when 4 => "1",
          when 5 => "1.25", when 6 => "1.5", when 8 => "2", when 16 => "4",
          when others => raise Constraint_Error) & "×");

   type Limits is record
      Low, High, Step : Integer;
      Cycle : Boolean;
   end record;
   Bounds : constant array (Field) of Limits :=
     [Theme => (0, 2, 1, True),
      Zoom => (0, 5, 1, True),
      Backdrop => (0, 2, 1, True),
      Font => (0, 3, 1, True),
      Size => (50, 250, 10, False),
      Ink => (0, 3, 1, True),
      Box => (0, 2, 1, True),
      Delay_Ms => (-10000, 10000, 100, False),
      Seek_Seconds => (1, 600, 1, False),
      Recent_Limit => (1, 50, 1, False),
      Remaining => (0, 1, 1, True),
      Resume_Enabled => (0, 1, 1, True),
      Hide_Seconds => (0, 60, 1, False),
      Locale | Audio_Language | Text_Language => (0, Language'Pos (Language'Last), 1, True),
      Default_Repeat => (0, 2, 1, True),
      Retention_Days => (0, 365, 1, False),
      Interface_Scale => (100, 200, 25, False), Default_Rotation => (0, 3, 1, True),
      Default_Speed => (1, 8, 1, True), Balance => (-100, 100, 5, False),
      Audio_Delay => (-500, 500, 10, False), Frame_Mib => (1, 8, 1, False),
      Subtitle_Kib => (64, 4_096, 64, False), Queue_Frames => (1, 32, 1, False),
      Icon_Theme | Restore_Tabs | Record_History | Clear_On_Save |
      Drop_Late | Preserve_Pitch | Autoplay | Auto_Captions | Capture_Captions => (0, 1, 1, True)];

   function Get (Item : Values; Key : Field) return Integer is (Item.Data (Key));

   procedure Set (Item : in out Values; Key : Field; Value : Integer) is
   begin
      if Value not in Bounds (Key).Low .. Bounds (Key).High then
         raise Constraint_Error;
      end if;
      Item.Data (Key) := Value;
   end Set;

   procedure Change (Item : in out Values; Key : Field; Forward : Boolean) is
      B : Limits renames Bounds (Key);
      Next : constant Integer := Get (Item, Key) + (if Forward then B.Step else -B.Step);
   begin
      Set (Item, Key, (if Next > B.High then (if B.Cycle then B.Low else B.High)
                       elsif Next < B.Low then (if B.Cycle then B.High else B.Low)
                       else Next));
   end Change;

   function Label (Item : Values; Key : Field) return String is
      N : constant Integer := Get (Item, Key);
      function Value return String is
      begin
         case Key is
            when Icon_Theme => return Text (if N = 0 then "pref.basic" else "pref.contrast");
            when Theme =>
               return (case N is
                         when 0 => Text ("pref.dark"),
                         when 1 => Text ("pref.light"),
                         when others => Text ("pref.contrast"));
            when Zoom =>
               return (case N is
                         when 0 => Text ("pref.fit"),
                         when 1 => "1x",
                         when 2 => "2x",
                         when 3 => "3x",
                         when 4 => "4x",
                         when others => Text ("pref.fill"));
            when Backdrop =>
               return (case N is
                         when 0 => Text ("pref.canvas"),
                         when 1 => Text ("pref.pane"),
                         when others => Text ("pref.toolbar"));
            when Font =>
               return (case N is
                         when 0 => Text ("pref.source"),
                         when 1 => Text ("pref.sans"),
                         when 2 => Text ("pref.serif"),
                         when others => Text ("pref.mono"));
            when Size | Interface_Scale | Balance => return N'Image & "%";
            when Ink =>
               return (case N is
                         when 0 => Text ("pref.source"),
                         when 1 => Text ("pref.white"),
                         when 2 => Text ("pref.yellow"),
                         when others => Text ("pref.cyan"));
            when Box =>
               return (case N is
                         when 0 => Text ("pref.source"),
                         when 1 => Text ("pref.shade"),
                         when others => Text ("pref.black"));
            when Delay_Ms | Audio_Delay => return N'Image & " ms";
            when Hide_Seconds => return (if N = 0 then Text ("pref.off") else N'Image & " s");
            when Seek_Seconds => return N'Image & " s";
            when Recent_Limit => return N'Image;
            when Remaining =>
               return (case N is
                         when 0 => Text ("pref.duration"),
                         when others => Text ("pref.time_left"));
            when Locale | Audio_Language | Text_Language =>
               return Language_Name (Language'Val (N));
            when Default_Repeat =>
               return Text (case N is
                              when 0 => "repeat.ONCE",
                              when 1 => "repeat.REPEAT_ITEM",
                              when others => "repeat.REPEAT_QUEUE");
            when Retention_Days => return (if N = 0 then Text ("pref.off") else N'Image);
            when Default_Speed => return Rate_Text (Speeds (N));
            when Default_Rotation => return Integer'Image (N * 90) & "°";
            when Frame_Mib | Queue_Frames => return N'Image;
            when Subtitle_Kib => return N'Image & " KiB";
            when Restore_Tabs | Record_History | Clear_On_Save |
              Drop_Late | Preserve_Pitch | Autoplay | Resume_Enabled | Auto_Captions | Capture_Captions =>
               return (case N is
                         when 0 => Text ("pref.off"),
                         when others => Text ("pref.on"));
         end case;
      end Value;
   begin
      return Text ("pref." & Ada.Characters.Handling.To_Lower (Key'Image)) & "   " & Value;
   end Label;
end Movies.Settings;
