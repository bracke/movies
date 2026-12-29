with Movies.Local_Path;
with Ada.Directories;
with Movies.History;
with Movies.Settings;
with Videolib.Subtitles.Drawing;
with Guikit.Shared_Bytes;
with Ada.Containers;
with Ada.Real_Time;
with Ada.Characters.Handling;

with Imagelib;
with Videolib.Frames;
with Videolib.Players;
with Videolib.Rendering;
with Videolib.Seeking;
with Videolib.Timestamps;
with Videolib.Subtitles.Scripts;
with Videolib.Thumbnails;

package body Movies.Playback is
   use Ada.Strings.Unbounded;
   package V renames Videolib;
   package P renames V.Players;
   use type V.Status_Code, P.Player_State, P.Subtitle_State;
   use type V.Tick, V.Track_Id;

   function Screenshot (Displayed : View) return Media.Picture is
     (if Settings.Get (Displayed.Status.Prefs, Settings.Capture_Captions) = 1 then Displayed.Frame
      else Displayed.Clean);

   protected body Channel is
      procedure Send (C : Command; Accepted : out Boolean) is
      begin
         if C.Kind = Save_Screenshot then
            Accepted := False;
         else
            Enqueue (C, Accepted);
         end if;
      end Send;

      procedure Enqueue (C : Command; Accepted : out Boolean) is
      begin
         Accepted := not Leaving;
         if Leaving then
            return;
         elsif C.Kind in Quit | Stop | Close_Media then
            V.Limits.Cancel (Token);
            Token := V.Limits.New_Token;
            if not Released and not Claimed then
               Export := (others => <>);
               Destination := Null_Unbounded_String;
            end if;
            --  Never lose a history clear or opt-out when the user immediately quits.
            declare
               Kept : Natural := 0;
            begin
               for I in 1 .. Count loop
                  if Pending (I).Kind in Toggle_History | Clear_History | Apply_Settings then
                     Kept := Kept + 1;
                     Pending (Kept) := Pending (I);
                  end if;
               end loop;
               Pending (Kept + 1 .. Count) := [others => <>];
               Count := Kept;
            end;
            Leaving := C.Kind = Quit;
         elsif Count > 0 and then C.Kind = Seek_To and then Pending (Count).Kind = Seek_To
           and then Pending (Count).Source = C.Source
         then
            Pending (Count) := C;
            return;
         elsif Count >= Pending'Last - 1 then
            Accepted := False;
            return;
         end if;
         Count := Count + 1;
         Pending (Count) := C;
      end Enqueue;

      procedure Settings_Result (Status : V.Status_Code) is
      begin
         Save_Result := Status;
         Save_Ready := True;
      end Settings_Result;

      entry Saved_Settings (Status : out V.Status_Code) when Save_Ready is
      begin
         Status := Save_Result;
         Save_Ready := False;
      end Saved_Settings;

      procedure Capture
        (C : Command; Frame : Media.Picture; Accepted : out Boolean;
         Confirmed : Unbounded_String := Null_Unbounded_String) is
      begin
         Accepted := False;
         if C.Kind = Save_Screenshot and then not Encoding and then not Completed and then Export.Width = 0
           and then Frame.Width in 1 .. 8_192 and then Frame.Height in 1 .. 8_192
           and then Frame.Width * Frame.Height <= 8_388_608
           and then Guikit.Shared_Bytes.Length (Frame.Pixels) = Frame.Width * Frame.Height * 4
           and then Enabled (Latest.Status, C)
         then
            Enqueue (C, Accepted);
            if Accepted then
               Export := Frame;
               Destination := C.Path;
               Expected := Confirmed;
            end if;
         end if;
      end Capture;

      procedure Release_Frame (Allowed : Boolean) is
      begin
         Claimed := False;
         if Allowed and then Export.Width > 0 and then not Leaving then
            Released := True;
         else
            Export := (others => <>);
            Destination := Null_Unbounded_String;
         end if;
      end Release_Frame;

      entry Next_Export (Frame : out Media.Picture; Path, Confirmation : out Unbounded_String;
         Done : out Boolean)
        when Released or Leaving is
      begin
         Done := not Released;
         Frame := Export;
         Path := Destination;
         Confirmation := Expected;
         Expected := Null_Unbounded_String;
         Export := (others => <>);
         Destination := Null_Unbounded_String;
         Encoding := Released;
         Released := False;
      end Next_Export;

      procedure Complete_Export (Status : V.Status_Code) is
      begin
         Result := Status;
         Encoding := False;
         Completed := True;
      end Complete_Export;

      procedure Poll_Export (S : in out Snapshot) is
      begin
         S.Exporting := Encoding or Released or Export.Width > 0;
         if Completed then
            if Result /= V.Ok then
               S.Error := Result;
            end if;
            Completed := False;
         end if;
      end Poll_Export;

      function Cancellation return V.Limits.Cancellation_Token is (Token);

      entry Wait_For_Work when Count > 0 or Completed or Leaving is
      begin
         null;
      end Wait_For_Work;

      procedure Take (C : out Command; Found : out Boolean) is
      begin
         Found := Count > 0;
         if Found then
            C := Pending (1);
            Claimed := C.Kind = Save_Screenshot;
            Pending (1 .. Count - 1) := Pending (2 .. Count);
            Pending (Count) := (others => <>);
            Count := Count - 1;
         end if;
      end Take;

      procedure Publish_Queue (Items : Queues.Vector) is
      begin
         Entries := Items;
      end Publish_Queue;

      function Queue return Queues.Vector is (Entries);

      procedure Publish_Recent (Items : Queues.Vector) is
      begin
         Saved := Items;
      end Publish_Recent;

      procedure Offer (Items : Queues.Vector; Forget, Accessed : Boolean) is
      begin
         Offered := Items;
         Offer_Pending := True;
         Forget_Pending := Forget_Pending or Forget;
         Open_Pending := Accessed or (Open_Pending and not Forget);
      end Offer;

      procedure Take_Offer (Items : out Queues.Vector; Changed, Forget, Accessed : out Boolean) is
      begin
         Changed := Offer_Pending;
         Forget := Forget_Pending;
         Accessed := Open_Pending;
         Items.Move (Offered);
         Offer_Pending := False;
         Forget_Pending := False;
         Open_Pending := False;
      end Take_Offer;

      function Recent return Queues.Vector is (Saved);

      procedure Publish (Value : View) is
      begin
         Frame_Changed := Frame_Changed or else Latest.Status.State /= Value.Status.State or else
           Guikit.Shared_Bytes.Serial (Latest.Frame.Pixels) /= Guikit.Shared_Bytes.Serial (Value.Frame.Pixels);
         Latest := Value;
         Published := True;
      end Publish;

      entry Wait_For_Frame when Frame_Changed or Leaving is
      begin
         Frame_Changed := False;
      end Wait_For_Frame;

      entry Initialized (Value : out View) when Published is
      begin
         Value := Latest;
      end Initialized;

      function Current return View is (Latest);
   end Channel;

   function Tuning (Prefs : Settings.Values) return P.Sound_Settings is
     ((Balance => Settings.Get (Prefs, Settings.Balance),
       Delay_Ms => Settings.Get (Prefs, Settings.Audio_Delay),
       Preserve_Pitch => Settings.Get (Prefs, Settings.Preserve_Pitch) = 1));

   task body Controller is separate;
   function Audio_Probe (Path : String) return Boolean is separate;
end Movies.Playback;
