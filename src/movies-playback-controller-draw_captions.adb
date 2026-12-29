separate (Movies.Playback.Controller)
procedure Draw_Captions (Image : in out Imagelib.Image; Drawn : out Boolean; Status : out V.Status_Code) is
   use Settings;
   Way : V.Subtitles.Drawing.Drawing_Options;
   Offset : constant V.Tick := V.Tick (Get (S.Prefs, Delay_Ms)) * 1_000_000;
   PTS : Time := S.Position;
begin
   Drawn := False;
   Status := V.Ok;
   if not PTS.Known or else PTS.Value < Offset
     or else (Offset < 0 and then PTS.Value > V.Tick'Last + Offset)
   then
      return;
   end if;
   PTS.Value := PTS.Value - Offset;
   Way.Text_Scale := Float (Get (S.Prefs, Size)) / 100.0;
   Way.Text.Family := To_Unbounded_String
     (case Get (S.Prefs, Font) is
         when 1 => "sans-serif", when 2 => "serif", when 3 => "monospace", when others => "");
   Way.Text.Recolour := Get (S.Prefs, Ink) > 0;
   Way.Text.Foreground :=
     (case Get (S.Prefs, Ink) is
         when 2 => (255, 230, 0, 255), when 3 => (0, 255, 255, 255), when others => (255, 255, 255, 255));
   Way.Text.Box := Get (S.Prefs, Box) > 0;
   if Get (S.Prefs, Box) = 2 then
      Way.Text.Background.Alpha := 255;
   end if;
   declare
      Value : constant String := Player.Subtitle_Text (PTS.Value, 4_100);
   begin
      S.Cue_Clipped := Value'Length > 4_096;
      S.Cue := To_Unbounded_String
        (if S.Cue_Clipped then Player.Subtitle_Text (PTS.Value) else Value);
   end;
   --  A few pixels of text on a small source cannot be recovered
   --  by the final GPU enlargement. Rasterize on an aspect-matched
   --  surface, keeping clean captures and original zoom unchanged.
   if Length (S.Cue) > 0 and Image.Height < 540 and Image.Width < 960 then
      declare
         Factor : constant Positive := Positive'Min
           ((720 + Image.Height - 1) / Image.Height, 1_280 / Image.Width);
      begin
         if Factor > 1 then
            Image := Imagelib.Scale (Image, Image.Width * Factor, Image.Height * Factor);
            Way.Video_Height := Image.Height;
         end if;
      end;
   end if;
   Player.Draw_Subtitles (Image, Drawn, Status, Way, PTS);
end Draw_Captions;
