--  One controller and a bounded mailbox per window.
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Movies.Commands; use Movies.Commands;
with Movies.Media;
with Videolib.Limits;

package Movies.Playback is
   --  One occurrence of a local file.
   --  @field Id Stable occurrence identifier.
   --  @field Path Local source path.
   type Queue_Item is record
      Id : Identity;
      Path : Ada.Strings.Unbounded.Unbounded_String;
   end record;
   --  Ordered snapshots of queue entries.
   package Queues is new Ada.Containers.Vectors (Positive, Queue_Item);
   --  Consistent frame and metadata publication.
   --  @field Status Transport and selection snapshot.
   --  @field Source Opened path.
   --  @field Revision Identity observed during preparation.
   --  @field Frame Displayed pixels with optional captions.
   --  @field Clean Original picture without text.
   type View is record
      Status : Snapshot;
      Source, Revision : Ada.Strings.Unbounded.Unbounded_String;
      Frame, Clean : Media.Picture;
   end record;
   --  Choose the picture to retain for PNG export.
   --  @param Displayed Last presented view, including its capture preference.
   --  @return Immutable image with optional visible captions and no interface elements.
   function Screenshot (Displayed : View) return Media.Picture;
   --  Bounded storage for controller requests.
   type Command_List is array (1 .. 65) of Command;
   --  Coordinate commands, immutable frames and a single pending export.
   --  @field Count Requests waiting for dispatch.
   --  @field Leaving Shutdown requested.
   --  @field Frame_Changed A new presentation awaits the window.
   --  @field Published Initial settings available.
   --  @field Latest Last complete view.
   --  @field Entries Published queue.
   --  @field Saved Published recent items.
   --  @field Offered Pending desktop paths.
   --  @field Offer_Pending Desktop update available.
   --  @field Forget_Pending Desktop removal requested.
   --  @field Open_Pending Desktop access event pending.
   --  @field Export Retained screenshot pixels.
   --  @field Destination Output path.
   --  @field Expected Confirmed PNG revision for guarded replacement.
   --  @field Claimed Export reserved.
   --  @field Released Controller released the export.
   --  @field Encoding Encoder owns a frame.
   --  @field Completed Encoder result available.
   --  @field Result Last export status.
   --  @field Token Open cancellation handle.
   protected type Channel is
      --  Nonblocking submission. Stop, close and quit discard transport work but preserve privacy changes.
      --  @param C Command copied into the queue.
      --  @param Accepted False if full or closing.
      procedure Send (C : Command; Accepted : out Boolean);
      --  Return the outcome of an explicit dialog save.
      --  @param Status Result of applying preferences and storing consent.
      procedure Settings_Result (Status : Videolib.Status_Code);
      --  Consume one dialog result independently of later playback events.
      --  @param Status Acknowledged save status.
      entry Saved_Settings (Status : out Videolib.Status_Code);
      --  Retain exactly one presented frame for export.
      --  @param C Save command tagged with the displayed session.
      --  @param Frame Displayed pixels selected when opening the export prompt.
      --  @param Accepted False when busy, stale or closing.
      --  @param Confirmed Optional revision of the PNG selected for replacement.
      procedure Capture
        (C : Command; Frame : Media.Picture; Accepted : out Boolean;
         Confirmed : Ada.Strings.Unbounded.Unbounded_String := Ada.Strings.Unbounded.Null_Unbounded_String);
      --  Authorize or reject a reserved capture.
      --  @param Allowed Controller accepted the generation and state at dispatch.
      procedure Release_Frame (Allowed : Boolean);
      --  Wait for an authorized image or shutdown.
      --  @param Frame Retained pixels transferred to the encoder.
      --  @param Path User-selected output path.
      --  @param Confirmation Original PNG revision or empty for exclusive creation.
      --  @param Done True when shutting down without a pending export.
      entry Next_Export
        (Frame : out Media.Picture; Path, Confirmation : out Ada.Strings.Unbounded.Unbounded_String;
         Done : out Boolean);
      --  Return the result of a PNG write.
      --  @param Status Encoder result for the controller.
      procedure Complete_Export (Status : Videolib.Status_Code);
      --  Consume outstanding export status.
      --  @param S Snapshot receiving progress and the first pending error.
      procedure Poll_Export (S : in out Snapshot);
      --  Get the token for a candidate open.
      --  @return Token for the current candidate open.
      function Cancellation return Videolib.Limits.Cancellation_Token;
      --  Sleep until a command arrives or the export worker has a result.
      entry Wait_For_Work;
      --  Controller only. Take the oldest surviving request.
      --  @param C Command when Found.
      --  @param Found False for an empty queue.
      procedure Take (C : out Command; Found : out Boolean);
      --  Replace the visible queue.
      --  @param Items Ordered occurrence IDs and paths after a structural change.
      procedure Publish_Queue (Items : Queues.Vector);
      --  Read the visible queue.
      --  @return Stable queue snapshot for the picker.
      function Queue return Queues.Vector;
      --  Replace the recent files list.
      --  @param Items Newest first. Empty when recording is disabled.
      procedure Publish_Recent (Items : Queues.Vector);
      --  Read the recent files list.
      --  @return Paths available to the recent files picker.
      function Recent return Queues.Vector;
      --  Publish desktop history separately from the persisted resume list.
      --  @param Items Recent movie paths including the newly opened movie.
      --  @param Forget Remove previously published desktop history.
      --  @param Accessed New successful open to report to the desktop.
      procedure Offer (Items : Queues.Vector; Forget, Accessed : Boolean);
      --  Consume pending changes on the window thread.
      --  @param Items Latest desktop list.
      --  @param Changed A publication is pending.
      --  @param Forget Clear prior desktop history before publishing.
      --  @param Accessed Report the first item as opened.
      procedure Take_Offer (Items : out Queues.Vector; Changed, Forget, Accessed : out Boolean);
      --  Controller only. Replace the latest immutable view.
      --  @param Value Snapshot retained until the next publication.
      procedure Publish (Value : View);
      --  Wake the window once for the latest frame or transport state change.
      entry Wait_For_Frame;
      --  Wait for initial settings and status.
      --  @param Value Initial view once the controller has loaded its local settings.
      entry Initialized (Value : out View);
      --  Read a consistent status and retained frame.
      --  @return View owned by the caller.
      function Current return View;
   private
      Save_Ready : Boolean := False;
      Save_Result : Videolib.Status_Code := Videolib.Ok;
      Pending : Command_List;
      --  Number of queued actions.
      Count : Natural range 0 .. 65 := 0;
      --  Permanent shutdown flag.
      Leaving : Boolean := False;
      --  Wakeup for the window.
      Frame_Changed : Boolean := False;
      --  Initial state is ready.
      Published : Boolean := False;
      --  Snapshot and retained pictures.
      Latest : View;
      --  Visible queue and recent files.
      Entries, Saved, Offered : Queues.Vector;
      Offer_Pending, Forget_Pending, Open_Pending : Boolean := False;
      procedure Enqueue (C : Command; Accepted : out Boolean);
      --  Retained export image.
      Export : Media.Picture;
      --  Output path and optional expected identity.
      Destination, Expected : Ada.Strings.Unbounded.Unbounded_String;
      --  Export workflow flags.
      Claimed, Released, Encoding, Completed : Boolean := False;
      --  Encoder status awaiting collection.
      Result : Videolib.Status_Code := Videolib.Ok;
      --  Cancellation handle for file preparation.
      Token : Videolib.Limits.Cancellation_Token := Videolib.Limits.New_Token;
   end Channel;

   --  Owns the sole player. Send Quit before leaving the enclosing scope.
   --  Folder is the private state directory or null to disable persistence.
   task type Controller (Bus : not null access Channel; Folder : access constant String; Allow_Resume : Boolean) is
      pragma Storage_Size (16 * 1024 * 1024);
   end Controller;
   --  Exercise a real player and sound device for up to ten seconds.
   --  @param Path Local audio-bearing fixture.
   --  @return True only after observing audio output and a player frame together.
   function Audio_Probe (Path : String) return Boolean;
end Movies.Playback;
