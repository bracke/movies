separate (Movies.GUI)
procedure Inspect (S : Snapshot; UI : in out Controls) is
   use Audiolib.Descriptions;
   function Localized return String is
      Raw : constant String := To_String (S.Details);
      Value : Unbounded_String;
      First : Positive := 1;
      function Translate (Token : String) return String is
        (if Token = "WARNING" then Text ("technical.warning")
         elsif Token = "INFORMATION" then Text ("technical.note")
         elsif Token = "ERROR" then Text ("error")
         elsif Token = "VIDEO_TRACK" then Text ("video")
         elsif Token = "AUDIO_TRACK" then Text ("audio")
         elsif Token = "SUBTITLE_TRACK" then Text ("captions")
         elsif Token = "PROFILE" then Text ("technical.profile")
         elsif Token = "DISABLED" then Text ("technical.disabled")
         elsif Token = "UNKNOWN_MATRIX" then Text ("technical.matrix")
         elsif Token = "UNKNOWN_RANGE" then Text ("technical.range")
         elsif Token = "UNKNOWN_PRIMARIES" then Text ("technical.primaries")
         elsif Token = "UNKNOWN_TRANSFER" then Text ("technical.transfer")
         elsif Token = "UPRIGHT" then Text ("technical.upright")
         elsif Token = "PROGRESSIVE" then Text ("technical.progressive")
         elsif Token = "PROTECTED_CONTENT" then Text ("technical.protected") & " " & Token
         elsif Token = "UNSUPPORTED_CODEC" then Text ("error.media") & " " & Token
         else Token);
   begin
      if Length (S.Cue) > 0 then
         Append (Value, S.Cue & ASCII.LF);
      end if;
      for I in Raw'Range loop
         if Raw (I) in ' ' | ASCII.LF then
            Append (Value, Translate (Raw (First .. I - 1)) & Raw (I));
            First := I + 1;
         end if;
      end loop;
      Append (Value, Translate (Raw (First .. Raw'Last)));
      return To_String (Value);
   end Localized;
   Details : constant String := Localized;
   Start : Positive := 1;
   procedure Add (Name : String; Kind : Action := Quit; Target : Videolib.Tick := 0) is
   begin
      UI.Rows.Append (Info_Row'(To_Unbounded_String (Name), Kind, Target));
   end Add;
   function Speaker (Position : Audiolib.Descriptions.Speaker_Position) return String is
     (case Position is
         when Front_Left => "FL", when Front_Right => "FR", when Front_Center => "FC",
         when Low_Frequency => "LFE", when Back_Left => "BL", when Back_Right => "BR",
         when Front_Left_Of_Center => "FLC", when Front_Right_Of_Center => "FRC", when Back_Center => "BC",
         when Side_Left => "SL", when Side_Right => "SR", when Top_Center => "TC",
         when Top_Front_Left => "TFL", when Top_Front_Center => "TFC", when Top_Front_Right => "TFR",
         when Top_Back_Left => "TBL", when Top_Back_Center => "TBC", when Top_Back_Right => "TBR",
         when Mono => "M", when Unassigned => "?");
   procedure Tracks (List : Selection; Kind : Action; Name : String) is
   begin
      for I in 1 .. List.Count loop
         Add ((if I = List.Current and (Kind /= Next_Subtitle or S.Captions) then "* " else "  ") &
                Name & I'Image & "  #" & List.Tracks (I)'Image &
                (case List.Languages (I) is
                   when Settings.Automatic => "",
                   when Settings.English => "  " & Text ("pref.english"),
                   when Settings.Danish => "  " & Text ("pref.danish"),
                   when Settings.German => "  " & Text ("pref.german")), Kind, Videolib.Tick (I));
      end loop;
   end Tracks;
begin
   UI.Rows.Clear;
   UI.Panel := Information;
   UI.Cursor := 1;
   UI.Dragging := False;
   Add (Clock_Text (S.Position) & " / " & Clock_Text (S.Length));
   Add (Text ("info.size") & (if S.Size_Known then S.Source_Bytes'Image & " B" else " ?"));
   if S.State in Playing | Paused | Ended then
      Add (Text ("info.buffered") & S.Metrics.Buffered'Image);
      if S.Metrics.Channels > 0 then
         declare
            Layout : Unbounded_String := To_Unbounded_String (Text ("info.channels") & S.Metrics.Channels'Image);
         begin
            for I in 1 .. S.Metrics.Channels loop
               Append (Layout, " " & Speaker (S.Metrics.Speakers (I)));
            end loop;
            Add (To_String (Layout));
         end;
      end if;
      Add (Text ("info.live") & S.Metrics.Live'Image & " B");
      Add (Text ("info.peak") & S.Metrics.Peak'Image & " B");
      Add (Text ("info.frames") & S.Metrics.Decoded'Image & " /" &
           S.Metrics.Presented'Image & " /" & S.Metrics.Dropped'Image);
   end if;
   Add (Text ("shortcut.output") & "  " &
        (if Settings.Output_Id (S.Prefs) = "" then Text ("sink.default") else Settings.Output_Id (S.Prefs)));
   if S.Audio_Position.Known and then S.Position.Known then
      declare
         Offset : constant Long_Long_Long_Integer :=
           (Long_Long_Long_Integer (S.Audio_Position.Value) - Long_Long_Long_Integer (S.Position.Value)) / 1_000_000;
      begin
         Add (Text ("sink.offset") & Offset'Image & " ms");
      end;
   end if;
   Tracks (S.Video, Next_Video, Text ("video"));
   Tracks (S.Audio, Next_Audio, Text ("audio"));
   Tracks (S.Text_Tracks, Next_Subtitle, Text ("captions"));
   for I in 1 .. S.Chapter_Count loop
      Add (Text ("chapter") & I'Image & "  " & Clock_Text ((True, S.Chapters (I))), Seek_To, S.Chapters (I));
   end loop;
   for I in Details'Range loop
      if Details (I) = ASCII.LF or else (I - Start >= 48 and Character'Pos (Details (I)) not in 128 .. 191) then
         Add (Details (Start .. I - 1));
         Start := (if Details (I) = ASCII.LF then I + 1 else I);
      end if;
   end loop;
   if Start <= Details'Last then
      Add (Details (Start .. Details'Last));
   end if;
end Inspect;
