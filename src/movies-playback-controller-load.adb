separate (Movies.Playback.Controller)
procedure Load (Path : String; Index : Natural; Hold : Boolean := False) is
   Candidate : Snapshot;
   First : Imagelib.Image;
   Selected : V.Track_Id;
   Loading : View := Model;
   Original : History.Name;
   Token : constant V.Limits.Cancellation_Token := Bus.Cancellation;
begin
   Loading.Status.State := Opening;
   Bus.Publish (Loading);
   if Media.Regular (Path) then
      Original := History.Revision (Path);
   end if;
   Media.Prepare (Path, Candidate, Selected, First, Token, Media.Budget (S.Prefs));
   if V.Limits.Is_Cancelled (Token) then
      return;
   end if;
   if Candidate.Error = V.Ok and then Original /= History.Revision (Path) then
      Candidate.Error := V.Unreadable;
   end if;
   if Candidate.Error /= V.Ok then
      S.Error := Candidate.Error;
      if S.Count = 0 then
         S.State := Failed;
      end if;
      return;
   end if;
   Remember;
   Forget_Current := False;
   Signature := Original;
   Reset_Presentation;
   if Index = 0 and then Allow_Resume and then History.Enabled (Store)
     and then Settings.Get (S.Prefs, Settings.Resume_Enabled) = 1
   then
      Resume_Point := History.Resume (Store, Path);
   end if;
   Candidate.Remember := History.Enabled (Store);
   Player.Stop;
   if Index = 0 then
      Items.Clear;
      Append_Item (Path);
   end if;
   Candidate.Index := Positive'Max (1, Index);
   Candidate.Count := Items.Last_Index;
   Candidate.Mode := (if Index = 0 then Repeat_Mode'Val (Settings.Get (S.Prefs, Settings.Default_Repeat))
                      else S.Mode);
   Candidate.Prefs := S.Prefs;
   Candidate.Turns := Settings.Get (S.Prefs, Settings.Default_Rotation);
   Candidate.Speed := Settings.Speeds (Settings.Get (S.Prefs, Settings.Default_Speed));
   Candidate.Volume := S.Volume;
   Candidate.Muted := S.Muted;
   Candidate.Id := (S.Id.Session + 1, 0);
   S := Candidate;
   Describe_Queue;
   Model.Source := To_Unbounded_String (Path);
   Model.Revision := Signature;
   Select_Defaults;
   Model.Frame := Media.Share (First, S.Turns);
   Model.Clean := Model.Frame;
   Raw := First;
   Refresh := False;
   Remember (Accessed => True);
   if not Hold and then (Index /= 0 or else Settings.Get (S.Prefs, Settings.Autoplay) = 1) then
      Start;
   end if;
end Load;
