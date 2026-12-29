separate (Movies.GUI.Session)
function Advance_Probe (Batch : GPU.Submission_Batch) return Boolean is
begin
   if Model.Status.State in Failed | Ended or Model.Status.Error /= Videolib.Ok then
      return False;
   end if;
   case Stage is
      when Prepare =>
         if Model.Status.State = Ready then
            if Model.Status.Length.Known and then Model.Status.Length.Value > 0
              and then Model.Status.Seekable
            then
               UI.Drag_Id := Model.Status.Id;
               UI.Dragging := True;
               Stage := Scrub;
            else
               Dispatch ((Key => K.Space, others => <>));
               Stage := Play_Clip;
            end if;
         end if;
      when Scrub =>
         if UI.Preview.Status /= Videolib.Would_Block then
            if UI.Preview.Status = Videolib.Ok then
               if not (for all Kind in GPU.Texture_Text_Atlas .. GPU.Texture_Dynamic =>
                                (for some V of Batch.Vertices => V.Texture = Kind)) then
                  return False;
               end if;
               Ada.Text_IO.Put_Line ("video + preview + glyphs");
            end if;
            End_Drag (Cancelled => False);
            Dispatch ((Key => K.Space, others => <>));
            Stage := Play_Clip;
         end if;
      when Play_Clip =>
         if Model.Status.Has_Frame and then Model.Status.Audible
           and then Model.Status.Audio_Position.Known
           and then Model.Status.Audio_Position.Value >= 80_000_000
         then
            Ada.Text_IO.Put_Line ("audio position ns" & Model.Status.Audio_Position.Value'Image);
            GPU.Settle_Readback (Device);
            if Batch.Dynamic_First = 0 or else not Pixels_Match or else
              not GPU.Readback_Region_Has_Ink (Device, 0, 34, Width, Height - Chrome) then
               return False;
            end if;
            Before_Switch := Model.Status.Id;
            Dispatch ((Key => K.D, others => <>));
            if UI.Input /= Device_Name then
               return False;
            end if;
            Dispatch ((Key => K.Enter, others => <>));
            Stage := Switched;
         end if;
      when Switched =>
         if Model.Status.Id /= Before_Switch then
            Dispatch ((Key => K.Space, others => <>));
            Stage := Adjust;
         end if;
      when Adjust =>
         if Model.Status.State = Paused then
            Dispatch ((Key => K.Tab, others => <>));
            if not UI.Keyboard or not Available (UI.Focus, Model.Status) then
               return False;
            end if;
            Dispatch ((Key => K.Comma, Primary => True, others => <>));
            if not UI.Editing then
               return False;
            end if;
            Publish_Accessibility;
            Accessible_Action ((Kind => A11y.Hosts.Focus_Request, Node => 1, others => <>));
            Dispatch ((Key => K.Down, others => <>));
            Dispatch ((Key => K.Right, others => <>));
            Dispatch ((Key => K.Escape, others => <>));
            if UI.Editing then
               return False;
            end if;
            Dispatch ((Key => K.Key_4, Primary => True, others => <>));
            if not (for some Row of UI.Rows => Row.Kind = Next_Audio) then
               return False;
            end if;
            Dispatch ((Key => K.Escape, others => <>));
            Before_Switch := Model.Status.Id;
            Dispatch ((Key => K.Home, others => <>));
            Stage := Seeked;
         end if;
      when Seeked =>
         if Model.Status.Id /= Before_Switch then
            if Model.Status.State /= Paused or not Model.Status.Position.Known
              or Model.Status.Position.Value /= 0 then
               return False;
            end if;
            Send (Set_Volume, Target => 50);
            Dispatch ((Key => K.M, others => <>));
            Stage := Verify;
         end if;
      when Verify =>
         if Model.Status.Muted and then Model.Status.Volume = 50 then
            Frozen := Model.Status;
            Checking_Tracks := Frozen.Audio.Count > 1 and Frozen.Text_Tracks.Count > 1;
            if Checking_Tracks then
               Dispatch ((Key => K.U, others => <>));
               Stage := Audio_Changed;
            else
               Resize_And_Turn;
            end if;
         end if;
      when Audio_Changed =>
         if Model.Status.Id /= Frozen.Id then
            if Model.Status.Audio.Current in 0 | Frozen.Audio.Current then
               return False;
            end if;
            Dispatch ((Key => K.K, others => <>));
            Stage := Text_Changed;
         end if;
      when Text_Changed =>
         if Model.Status.Captions and Caption_Visible then
            if Model.Status.Text_Tracks.Current = Frozen.Text_Tracks.Current then
               return False;
            end if;
            Dispatch ((Key => K.S, Primary => True, others => <>));
            Frozen := Model.Status;
            Ada.Text_IO.Put_Line ("audio" & Frozen.Audio.Current'Image &
              " captions" & Frozen.Text_Tracks.Current'Image & " " & To_String (Frozen.Cue));
            Resize_And_Turn;
         end if;
      when Resizing =>
         if Width /= Prior_Width and then Model.Status.Turns = Iteration mod 4 then
            if not Same_Presentation then
               return False;
            end if;
            GPU.Settle_Readback (Device);
            if not Pixels_Match then
               return False;
            end if;
            if Iteration < 8 then
               Resize_And_Turn;
            else
               Dispatch ((Key => K.F11, others => <>));
               Stage := Expanded;
               Win.Dirty := True;
            end if;
         end if;
      when Expanded =>
         if UI.Fullscreen then
            if not Same_Presentation or else
              (Checking_Tracks and then (not Caption_Visible or Model.Status.Cue /= Frozen.Cue)) then
               return False;
            end if;
            GPU.Settle_Readback (Device);
            if not Pixels_Match or else
              not GPU.Readback_Region_Has_Ink (Device, 0, 34, Width, Height - Chrome) then
               return False;
            end if;
            Dispatch ((Key => K.Escape, others => <>));
            Stage := Restored;
            Win.Dirty := True;
         end if;
      when Restored =>
         if not UI.Fullscreen and not UI.Hidden then
            if not Same_Presentation then
               return False;
            end if;
            GPU.Settle_Readback (Device);
            if Pixels_Match and then GPU.Readback_Region_Has_Ink (Device, 0, 34, Width, Height - Chrome)
            then
               Dispatch ((Key => K.W, Primary => True, others => <>));
               Stage := Closed;
            else
               return False;
            end if;
         end if;
      when Closed =>
         if Model.Status.State = Empty and not Model.Status.Has_Frame then
            Result := Pass;
            return False;
         end if;
   end case;
   return True;
end Advance_Probe;
