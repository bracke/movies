separate (Movies.GUI.Session)
function Check_Transfer return Boolean is
   --  A peer in the probe's temporary directory exercises both sides of the
   --  window protocol without sending a movie to a user's desktop session.
   Peer, Older : History.Store;
   LF : constant Character := ASCII.LF;
   Leading : constant String := (if Right_To_Left then "10000" else "0");
   Bounds : constant String := "peer" & LF & "-500000" & LF & "-500000" & LF & "1000000" & LF & "1000000" & LF;
   Message : Unbounded_String;
   function Wait_For (State : Phase; Exported : Boolean := False) return Boolean is
   begin
      for Attempt in 1 .. 1_000 loop
         Model := Bus.Current;
         if Model.Status.State = State and (not Exported or Length (Model.Parcel) > 0) then
            return True;
         end if;
         delay 0.002;
      end loop;
      return False;
   end Wait_For;
   procedure Poll_Now is
   begin
      Next_Check := Clock;
      Exchange (Poll);
   end Poll_Now;
begin
   History.Initialize (Peer, Hostkit.Fs.Join (Root, "window-2"));
   if Window_Number /= 1 or else not History.Publish (Peer, History.Location, To_Unbounded_String (Bounds)) then
      return False;
   end if;
   declare
      Gone : History.Store;
   begin
      History.Initialize (Gone, Hostkit.Fs.Join (Root, "window-4"));
      if not History.Publish (Gone, History.Location, To_Unbounded_String (Bounds)) then
         return False;
      end if;
   end;
   if Length (History.Fetch (Hostkit.Fs.Join (Root, "window-4"), History.Location)) > 0 then
      return False;
   end if;
   History.Initialize (Older, Hostkit.Fs.Join (Root, "window-3"));
   if not History.Publish (Older, History.Location, To_Unbounded_String ("old" & Bounds (5 .. Bounds'Last)))
     or else not History.Publish
       (Peer, History.Location, Bounds & Window_Id & LF & LF & LF & "2" & LF & Leading & LF)
   then
      return False;
   end if;
   Poll_Now;
   if UI.Join_Tab /= 1 then
      return False;
   end if;
   if not History.Publish (Peer, History.Location, To_Unbounded_String (Bounds & LF & LF & LF & "2" & LF)) then
      return False;
   end if;
   Poll_Now;
   if UI.Join_Tab /= 0 then
      return False;
   end if;
   Send (Open_Files, Paths.First_Element);
   if not Wait_For (Ready) then
      return False;
   end if;
   --  Use actual logical-to-native scaling on the title press and drag.
   declare
      X, Y : Glfw.Size;
      A, B : Float;
   begin
      Win.Get_Size (X, Y);
      A := 48.0 * Float (X) / Float (Width);
      B := 46.0 * Float (Y) / Float (Height);
      Dispatch ((Motion => True, X => A, Y => B, others => <>));
      Dispatch ((Click => True, Pressed => True, X => A, Y => B, others => <>));
      Dispatch ((Motion => True, X => A, Y => B * 3.0, others => <>));
      Poll_Now;
      if Destination /= "peer" or Drop_X < 0 then
         return False;
      end if;
      Dispatch ((Click => True, X => A, Y => B * 3.0, others => <>));
   end;
   if Destination /= "peer" or else not Wait_For (Ready, True) then
      return False;
   end if;
   Poll_Now;
   Message := History.Fetch (Hostkit.Fs.Join (Root, "window-1"), History.Offer);
   if Message /= Model.Parcel or else not History.Publish (Peer, History.Location, Bounds & LF & LF & Sent & LF) then
      return False;
   end if;
   Poll_Now;
   if not Wait_For (Empty) or else not History.Publish (Peer, History.Offer, Message) then
      return False;
   end if;
   declare
      Id : constant String := Slice (Message, 1, Index (Message, "" & LF) - 1);
   begin
      if not History.Publish
       (Peer, History.Location, Bounds & Window_Id & LF & Id & LF & LF) then
         return False;
      end if;
      Poll_Now;
      if not Wait_For (Ready) or else Model.Receipt /= Id or else not Model.Status.Has_Frame then
         return False;
      end if;
   end;
   --  An unresponsive receiver must never take ownership of the source.
   Exchange (Drag_Out, 1);
   if not Wait_For (Ready, True) then
      return False;
   end if;
   Poll_Now;
   if Moving /= 1 or Length (Sent) = 0 then
      return False;
   end if;
   Exchange (Begin_Move, 1);
   if not UI.Busy then
      return False;
   end if;
   UI.Busy := False;
   Expires := Clock;
   Poll_Now;
   return UI.Busy and then Moving = 0 and then Bus.Current.Status.Has_Frame and then
     Length (History.Fetch (Hostkit.Fs.Join (Root, "window-1"), History.Offer)) = 0;
end Check_Transfer;
