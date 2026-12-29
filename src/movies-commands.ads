--  @summary
--  Playback requests, capability checks and presentation snapshots.

with Ada.Strings.Unbounded;
with Movies.Settings;
with Videolib;
with Videolib.Timestamps;
with Videolib.Players;

package Movies.Commands is
   --  Validate commands against a snapshot before dispatch. A session identifies an open source and
   --  its generation changes across discontinuities. Use both values when matching asynchronous results.
   --  Positions are in nanoseconds. Check Known before reading a timestamp. The queue count is limited to 1,000.
   --  Each snapshot stores up to 64 choices per track kind and 128 chapter timestamps.

   use Ada.Strings.Unbounded;
   use type Videolib.Tick;
   --  Media timestamp with explicit availability.
   subtype Time is Videolib.Timestamps.Timestamp;
   --  State visible to the user.
   --  @enum Empty No item loaded.
   --  @enum Opening Preparing a candidate.
   --  @enum Ready First frame prepared.
   --  @enum Playing Advancing on the player clock.
   --  @enum Paused Holding the current frame.
   --  @enum Seeking Waiting for a new position.
   --  @enum Stopped Playback stopped.
   --  @enum Ended Reached the end.
   --  @enum Failed Playback failed.
   --  @enum Closing Shutdown in progress.
   type Phase is (Empty, Opening, Ready, Playing, Paused, Seeking, Stopped, Ended, Failed, Closing);
   --  End of item policy.
   --  @enum Once Advance without wrapping.
   --  @enum Repeat_Item Restart this item.
   --  @enum Repeat_Queue Wrap at the end of the queue.
   type Repeat_Mode is (Once, Repeat_Item, Repeat_Queue);
   --  Shared transport and interface operations.
   --  @enum Open_Files Replace the source.
   --  @enum New_Tab Create an empty tab.
   --  @enum Select_Tab Switch to a tab by index.
   --  @enum Close_Tab Close a tab by index or the active tab.
   --  @enum Reopen_Tab Restore the last closed tab.
   --  @enum Close_Others Keep only the selected tab.
   --  @enum Reorder_Tab Move the given tab to a new index.
   --  @enum Open_Tab Open a path in a new tab or a specified existing tab.
   --  @enum Export_Tab Prepare a transfer to another window.
   --  @enum Restore_Session Load the saved window on an empty launch.
   --  @enum Import_Tab Accept serialized tab state.
   --  @enum Finish_Move Remove the transferred tab after acknowledgement.
   --  @enum Close_Right Close tabs after the selected tab.
   --  @enum Close_Media Unload the source.
   --  @enum Quit Shut down the controller.
   --  @enum Play Start or resume playback.
   --  @enum Pause Hold the picture and discard queued audio.
   --  @enum Toggle_Play Switch between play and pause.
   --  @enum Stop Return to the beginning and stop.
   --  @enum Seek_To Seek to an absolute time.
   --  @enum Seek_By Seek by a signed offset.
   --  @enum Previous_Item Go to the previous item.
   --  @enum Next_Item Go to the next item.
   --  @enum Select_Item Open a queue occurrence.
   --  @enum Queue_Add Append a local path.
   --  @enum Queue_Remove Remove an inactive occurrence.
   --  @enum Move_Up Move a row earlier.
   --  @enum Move_Down Move a row later.
   --  @enum Set_Repeat Change end of item behavior.
   --  @enum Toggle_History Change recording consent.
   --  @enum Clear_History Forget saved history.
   --  @enum Open_Recent Reopen a recent path.
   --  @enum Step_Forward Show the next decoded frame.
   --  @enum Step_Backward Show the preceding decoded frame.
   --  @enum Set_Volume Set gain percentage.
   --  @enum Adjust_Volume Change gain by a signed percentage at execution time.
   --  @enum Adjust_Rate Step through the rate table at execution time.
   --  @enum Toggle_Mute Toggle output silence.
   --  @enum Set_Rate Change speed in quarter units.
   --  @enum Select_Device Switch sound output.
   --  @enum Next_Audio Choose or cycle audio.
   --  @enum Next_Video Choose or cycle video.
   --  @enum Apply_Settings Commit a validated draft.
   --  @enum Rotate Turn the picture clockwise.
   --  @enum Next_Subtitle Choose or cycle caption tracks.
   --  @enum Subtitles Toggle the caption overlay.
   --  @enum Open_Subtitle Read an explicitly selected text file.
   --  @enum Save_Screenshot Request PNG export.
   type Action is
     (New_Tab, Select_Tab, Close_Tab, Reopen_Tab, Close_Others, Reorder_Tab, Open_Tab,
      Export_Tab, Restore_Session, Import_Tab, Finish_Move, Close_Right,
      Open_Files, Close_Media, Quit, Play, Pause, Toggle_Play, Stop, Seek_To, Seek_By,
      Previous_Item, Next_Item, Select_Item, Queue_Add, Queue_Remove, Move_Up, Move_Down, Set_Repeat,
      Toggle_History, Clear_History, Open_Recent, Step_Forward, Step_Backward,
      Set_Volume, Adjust_Volume, Toggle_Mute, Set_Rate, Adjust_Rate, Select_Device, Next_Audio, Next_Video,
      Apply_Settings, Rotate, Next_Subtitle, Subtitles, Open_Subtitle, Save_Screenshot);
   --  Monotonic identifier within one controller lifetime.
   type Identity is range 0 .. 2 ** 63 - 1;
   --  Identity carried by asynchronous work.
   --  @field Session Successful open number.
   --  @field Generation Discontinuity counter within the session.
   type Stamp is record
      Session, Generation : Identity := 0;
   end record;
   --  Chronologically ordered chapter positions.
   type Marks is array (1 .. 128) of Videolib.Tick;
   --  Playable source track identifiers.
   type Track_List is array (1 .. 64) of Videolib.Track_Id;
   --  Language parallel to each playable track.
   type Track_Languages is array (1 .. 64) of Settings.Language;
   --  Track choices for one media kind.
   --  @field Languages Base languages in track order.
   --  @field Preferred Container default index or zero.
   --  @field Tracks Playable identifiers.
   --  @field Count Number of populated slots.
   --  @field Current Selected index or zero.
   type Selection is record
      Languages : Track_Languages := [others => Settings.Automatic];
      Preferred : Natural range 0 .. 64 := 0;
      Tracks : Track_List := [others => Videolib.No_Track];
      Count, Current : Natural range 0 .. 64 := 0;
   end record;
   --  Resolve language and container preferences.
   --  @param List Playable tracks in source order.
   --  @param Wanted Preferred base language.
   --  @return Best matching index, the default, the first available or zero.
   function Choose (List : Selection; Wanted : Settings.Language) return Natural;
   --  Maximum number of independent queues per window.
   Max_Tabs : constant := 64;
   --  Current source paths indexed in tab order.
   type Tab_Names is array (1 .. Max_Tabs) of Unbounded_String;
   --  Tab strip published with each playback update.
   --  @field Active Current one-based tab index.
   --  @field Count Number of open tabs.
   --  @field Names Source paths in display order.
   --  @field Reopen Whether a recently closed tab is available.
   type Tab_State is record
      Active, Count : Positive range 1 .. Max_Tabs := 1;
      Names : Tab_Names;
      Reopen : Boolean := False;
   end record;

   --  Controller state observed in one read.
   --  @field Tabs Current window tabs.
   --  @field Id Source and generation stamp.
   --  @field State Transport phase.
   --  @field Position Presented frame time.
   --  @field Length Known source duration.
   --  @field Requested Latest seek destination.
   --  @field Audio_Position Position reported by the audio output.
   --  @field Seekable Source supports navigation.
   --  @field Audible Active device output.
   --  @field Has_Audio Playable sound track present.
   --  @field Has_Text Text track available.
   --  @field External_Captions An external script is selected even when hidden.
   --  @field Captions Overlay enabled.
   --  @field Has_Frame Presentation pixels available.
   --  @field Index Current queue index.
   --  @field Count Queue length.
   --  @field Mode Repeat policy.
   --  @field Remember History consent.
   --  @field Silent_Prompt Awaiting a decision on silent playback.
   --  @field Exporting Screenshot job in progress.
   --  @field Audio Sound tracks.
   --  @field Video Picture tracks.
   --  @field Text_Tracks Subtitle tracks.
   --  @field Turns Clockwise quarter turns.
   --  @field Volume Stored gain percentage.
   --  @field Muted Device gain forced to zero.
   --  @field Prefs Validated settings.
   --  @field Speed Speed measured in quarters.
   --  @field Chapters Ordered chapter starts.
   --  @field Chapter_Count Populated chapter count.
   --  @field Occurrence Stable queue item identifier.
   --  @field Queue_Revision Sequence number of structural edits.
   --  @field Metrics Player counters and memory usage.
   --  @field Source_Bytes File size in bytes.
   --  @field Size_Known Whether Source_Bytes is available.
   --  @field Title Display title.
   --  @field Details Inspector metadata.
   --  @field Cue_Clipped Active caption exceeded the accessible text limit.
   --  @field Cue Active plain subtitle text.
   --  @field Error Latest operation status.
   type Snapshot is record
      Tabs : Tab_State;
      Id : Stamp;
      State : Phase := Empty;
      Position, Length, Requested, Audio_Position : Time;
      Seekable, Audible, Has_Audio, Has_Text, Captions, Has_Frame : Boolean := False;
      External_Captions : Boolean := False;
      Index, Count : Natural range 0 .. 1_000 := 0;
      Mode : Repeat_Mode := Once;
      Remember : Boolean := False;
      Silent_Prompt : Boolean := False;
      Exporting : Boolean := False;
      Audio, Video, Text_Tracks : Selection;
      Turns : Natural range 0 .. 3 := 0;
      Volume : Natural range 0 .. 100 := 100;
      Muted : Boolean := False;
      Prefs : Settings.Values;
      Speed : Positive range 1 .. 16 := 4;
      Chapters : Marks := [others => 0];
      Chapter_Count : Natural range 0 .. 128 := 0;
      Occurrence, Queue_Revision : Identity := 0;
      Metrics : Videolib.Players.Session_Metrics;
      Source_Bytes : Videolib.Byte_Count := 0;
      Size_Known : Boolean := False;
      Cue_Clipped : Boolean := False;
      Title, Details, Cue : Unbounded_String;
      Error : Videolib.Status_Code := Videolib.Ok;
   end record;
   --  Only an explicit dialog save applies consent and one-shot history actions.
   Save_Dialog : constant Videolib.Tick := 1;
   --  Quit with this target carries the last windowed dimensions in Prefs.
   Save_Window_Size : constant Videolib.Tick := 1;
   --  Request and snapshot it refers to.
   --  @field Kind Requested operation.
   --  @field Target Time, index or scalar interpreted by the operation.
   --  @field Path Local path or device name.
   --  @field Start_Paused Prepare without autoplay.
   --  @field Source Session and generation at dispatch.
   --  @field Prefs Proposed settings.
   --  @field Origin Source tab index for reordering.
   type Command is record
      Kind : Action := Quit;
      Target : Videolib.Tick := 0;
      Path : Unbounded_String;
      Start_Paused : Boolean := False;
      Source : Stamp;
      Prefs : Settings.Values;
      Origin : Natural range 0 .. Max_Tabs := 0;
   end record;

   --  Insert a valid chapter into the ordered list.
   --  @param S Snapshot receiving a bounded chronological chapter list.
   --  @param Start Source timestamp. Unknown, invalid and duplicate marks are ignored.
   procedure Add_Chapter (S : in out Snapshot; Start : Time);
   --  Find a chapter in the chosen direction.
   --  @param S Current snapshot with ordered chapter starts.
   --  @param Forward Select the following start when true, otherwise the preceding start.
   --  @return Unknown if seeking is unavailable or there is no adjacent chapter.
   function Adjacent_Chapter (S : Snapshot; Forward : Boolean) return Time;

   --  Validate capability and arguments against the current session.
   --  @param S Latest published state.
   --  @param C Proposed operation.
   --  @return True only for a legal request.
   function Enabled (S : Snapshot; C : Command) return Boolean;
   --  Volume state after a successful operation.
   --  @field Volume Retained gain percentage.
   --  @field Output Gain applied to the device.
   --  @field Muted Whether output is suppressed.
   type Gain_Change is record
      Volume, Output : Videolib.Players.Gain_Percent;
      Muted : Boolean;
   end record;
   --  Compute the new gain without touching the device.
   --  @param S Current volume and mute state.
   --  @param C Enabled volume or mute action.
   --  @return Stored volume, effective device gain and mute indicator after acknowledgement.
   --  @exception Assertion_Error C is not an enabled volume or mute action.
   function Gain_For (S : Snapshot; C : Command) return Gain_Change
     with Pre => C.Kind in Set_Volume | Adjust_Volume | Toggle_Mute and then Enabled (S, C);
   --  Resolve explicit and cyclic selection.
   --  @param List Nonempty list of playable tracks in the command's source generation.
   --  @param Target One-based selection or zero to cycle.
   --  @return Index of the track to send to Videolib.
   --  @exception Assertion_Error The list is empty or Target is outside zero through List.Count.
   function Track_Index (List : Selection; Target : Videolib.Tick) return Positive
     with Pre => List.Count > 0 and Target in 0 .. Videolib.Tick (List.Count);

   --  Saturating relative seek or bounded absolute seek for an enabled command.
   --  @param S Current presentation state.
   --  @param C Enabled Seek_To or Seek_By operation.
   --  @return Nonnegative target in nanoseconds.
   --  @exception Assertion_Error C is not an enabled seek action.
   function Destination (S : Snapshot; C : Command) return Videolib.Tick
     with Pre => C.Kind in Seek_To | Seek_By and then Enabled (S, C);
   --  Map a timeline coordinate without overflowing even at Tick'Last.
   --  @param Length Known nonnegative duration in nanoseconds.
   --  @param X Offset in the inclusive range zero through Width.
   --  @param Width Last track coordinate.
   --  @return Target rounded down.
   --  @exception Assertion_Error Length is negative or X exceeds Width.
   function At_Pixel (Length : Videolib.Tick; X : Natural; Width : Positive) return Videolib.Tick
     with Pre => Length >= Videolib.Tick'(0) and then X <= Width;
   --  Exercise a simulated sound clock and stale-frame rejection without devices.
   --  @return True when the smoke checks pass.
   function Smoke return Boolean;
end Movies.Commands;
