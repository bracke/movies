separate (Movies.Playback.Controller)
procedure Update is
   use type Ada.Real_Time.Time, Ada.Real_Time.Time_Span;
   Current : P.Player_State;
   --  Poll the asynchronous reader once so completion cannot suppress a pending refresh.
   Caption_State : constant P.Subtitle_State := Player.Subtitles;
   Audio : constant V.Track_Id := Player.Audio_Track;
   Number : Natural := Player.Serial;
   Frame : V.Frames.Frame;
   Report : V.Rendering.Render_Report;
   Status : V.Status_Code;
   Was : constant Phase := S.State;
begin
   Player.Check_Output;
   Current := Player.State;
   if Current = P.Idle then
      Refresh := False;
      return;
   elsif Current = P.Failed then
      Refresh := False;
      S.State := Failed;
      S.Error := Player.Failure;
      S.Audible := False;
      return;
   end if;
   S.Metrics := Player.Metrics;
   S.Audio.Current := 0;
   for I in 1 .. S.Audio.Count loop
      if Audio = S.Audio.Tracks (I) then
         S.Audio.Current := I;
         exit;
      end if;
   end loop;
   S.Audible := Current = P.Playing and then Player.Sound_Heard;
   if S.Audible or Current /= P.Playing or S.State = Seeking then
      Last_Audio := Ada.Real_Time.Clock;
   elsif S.Has_Audio and then not Silent_Approved and then not S.Silent_Prompt
     and then Ada.Real_Time.Clock > Last_Audio + Ada.Real_Time.Milliseconds (500)
   then
      Player.Apply (P.Hold, S.Error);
      Current := Player.State;
      if Current = P.Paused then
         New_Generation;
         S.Silent_Prompt := True;
      end if;
   end if;
   if S.Captions and then Caption_State = P.Unavailable then
      S.Error := Player.Subtitle_Failure;
      S.Captions := False;
      Refresh := True;
   end if;
   S.State := (case Current is
                  when P.Playing => Playing, when P.Paused => Paused, when others => Ended);
   if Number /= Serial or Refresh then
      Player.Current_Frame (Frame, Number);
      if not Frame.Is_Null then
         S.Audio_Position := Player.Audio_Position;
         if S.Turns = 0 and not S.Captions then
            Media.Present (Frame, Model.Clean, Status);
         else
            V.Rendering.Render (Frame, Raw, Report, Status, Media.Options, Media.Budget (S.Prefs));
            if Status = V.Ok then
               Model.Clean := Media.Share (Raw, S.Turns);
            end if;
         end if;
         if Status /= V.Ok then
            Player.Stop;
            Reset_Presentation;
            S.State := Failed;
            S.Error := Status;
            S.Has_Frame := False;
            Model.Frame := (others => <>);
            return;
         end if;
         Serial := Number;
         S.Position := V.Seeking.Frame_Time (Frame);
         S.Has_Frame := True;
         if S.State = Playing and then S.Position.Known and then S.Remember and then not Forget_Current
           and then Ada.Real_Time.Clock - Last_Save >= Ada.Real_Time.Seconds (30)
         then
            Remember;
         end if;
         S.Cue_Clipped := False;
         S.Cue := Null_Unbounded_String;
         Refresh := S.Captions and then Caption_State = P.Loading;
         if S.Captions and then Caption_State = P.Shown then
            declare
               Overlay : Imagelib.Image := Raw;
               Drawn : Boolean;
            begin
               Draw_Captions (Overlay, Drawn, Status);
               Model.Frame := (if Drawn and Status = V.Ok then Media.Share (Overlay, S.Turns)
                               else Model.Clean);
               if Status /= V.Ok then
                  S.Error := Status;
               end if;
            end;
         else
            Model.Frame := Model.Clean;
         end if;
      end if;
   end if;
   if S.State = Ended then
      S.Audio_Position := Player.Audio_Position;
   end if;
   if S.State = Ended and Was = Playing then
      if S.Mode = Repeat_Item then
         Player.Apply (P.Continue_Playing, S.Error);
         if S.Error = V.Ok then
            New_Generation;
            S.State := Playing;
         end if;
      elsif S.Index < S.Count then
         Load (Name_At (S.Index + 1), S.Index + 1);
      elsif S.Mode = Repeat_Queue then
         Load (Name_At (1), 1);
      end if;
   end if;
end Update;
