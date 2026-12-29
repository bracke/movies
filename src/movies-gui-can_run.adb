separate (Movies.GUI)
function Can_Run (S : Snapshot; Item : Settings.Shortcut) return Boolean is
   Actions : constant array (Settings.Shortcut) of Action :=
     [Settings.Close_File => Close_Tab, Settings.Recent => Open_Recent,
      Settings.Toggle => Toggle_Play, Settings.Halt => Stop,
      Settings.Previous => Previous_Item, Settings.Following => Next_Item,
      Settings.Back | Settings.Forward => Seek_By, Settings.Beginning => Seek_To,
      Settings.Step_Back => Step_Backward, Settings.Step_Next => Step_Forward,
      Settings.Repeat_Mode => Set_Repeat, Settings.Video_Track => Next_Video, Settings.Turn => Rotate,
      Settings.Audio_Track => Next_Audio, Settings.Output => Select_Device, Settings.Mute => Toggle_Mute,
      Settings.Captions => Subtitles, Settings.Text_Track => Next_Subtitle, Settings.Earlier => Move_Up,
      Settings.Later => Move_Down, Settings.Remove => Queue_Remove, others => Quit];
   function Can (Kind : Action; Value : Videolib.Tick := 0) return Boolean is
     (Enabled (S, (Kind => Kind, Source => S.Id, Target => Value, others => <>)));
begin
   case Item is
      when Settings.Open_File | Settings.Exit_App | Settings.Theme_Mode | Settings.Fullscreen |
           Settings.Zoom_Mode | Settings.History | Settings.Erase | Settings.Settings_Panel => return True;
      when Settings.Create_Tab | Settings.Open_New => return Can (New_Tab);
      when Settings.Restore_Tab => return Can (Reopen_Tab);
      when Settings.Tab_Next | Settings.Tab_Previous => return S.Tabs.Count > 1 and not S.Exporting;
      when Settings.Other_Tabs => return Can (Close_Others, Videolib.Tick (S.Tabs.Active));
      when Settings.Right_Tabs => return Can (Close_Right, Videolib.Tick (S.Tabs.Active));
      when Settings.Detach_Tab => return not S.Exporting and S.State /= Opening;
      when Settings.Close_File => return S.State = Opening or else Can (Close_Tab);
      when Settings.Capture => return S.Has_Frame and not S.Exporting;
      when Settings.Add_File => return S.Count < 1_000;
      when Settings.Slower => return Can (Set_Rate, 4) and S.Speed > 1;
      when Settings.Faster => return Can (Set_Rate, 4) and S.Speed < 16;
      when Settings.Quieter => return Can (Set_Volume) and S.Volume > 0;
      when Settings.Louder => return Can (Set_Volume) and S.Volume < 100;
      when Settings.Load_Text => return S.State in Playing | Paused | Ended;
      when Settings.Inspector | Settings.Queue => return S.Count > 0;
      when others => return Can (Actions (Item));
   end case;
end Can_Run;
