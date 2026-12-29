--  @summary
--  Cancellable scrub thumbnails independent of active playback.

with Ada.Strings.Unbounded;
with Movies.Commands;
with Movies.Media;
with Videolib.Limits;

package Movies.Previews is
   --  A single worker serves the most recent request. Each new job invalidates the previous token and
   --  clears the visible result. Check the result status and generation before displaying retained pixels.
   --  The worker uses a 32-slot cache and a separate session budget of 128 MiB.

   --  One scrub preview request.
   --  @field Id Playback generation.
   --  @field Path Local source file.
   --  @field Target Requested time in nanoseconds.
   --  @field Revision Expected file identity.
   --  @field Video Selected video stream.
   --  @field Turns Display rotation in quarter turns.
   --  @field Frame_Mib Frame pixel limit in multiples of 1,048,576.
   --  @field Token Cancellation handle.
   type Job is record
      Id : Commands.Stamp;
      Path : Ada.Strings.Unbounded.Unbounded_String;
      Target : Videolib.Tick := 0;
      Revision : Ada.Strings.Unbounded.Unbounded_String;
      Video : Videolib.Track_Id := Videolib.No_Track;
      Turns : Natural range 0 .. 3 := 0;
      Frame_Mib : Positive range 1 .. 8 := 8;
      Token : Videolib.Limits.Cancellation_Token;
   end record;
   --  Thumbnail and decoded position.
   --  @field Id Playback generation.
   --  @field Actual Observed presentation time.
   --  @field Frame Bounded preview pixels.
   --  @field Status Extraction outcome.
   type Result is record
      Id : Commands.Stamp;
      Actual : Commands.Time;
      Frame : Media.Picture;
      Status : Videolib.Status_Code := Videolib.Would_Block;
   end record;
   --  Exchange only the latest requested thumbnail.
   --  @field Latest Most recent request.
   --  @field Shown Last accepted result.
   protected type Mailbox is
      --  Keep the latest drag target and discard cancelled results before the window can see them.

      --  Replace any pending thumbnail.
      --  @param Item Latest request. A new token replaces any supplied token.
      procedure Request (Item : Job);
      --  Stop the current preview.
      --  @param Closing True for permanent shutdown, false on release.
      procedure Cancel (Closing : Boolean := False);
      --  Wait for a request or shutdown.
      --  @param Item Newest pending request for the sole worker.
      --  @param Done True when the worker must exit.
      entry Take (Item : out Job; Done : out Boolean);
      --  Publish a result if still current.
      --  @param Item Completed request, ignored if superseded.
      --  @param Value Bounded preview and observed timestamp.
      procedure Publish (Item : Job; Value : Result);
      --  Read the visible preview.
      --  @return Most recent result, empty while pending or cancelled.
      function Current return Result;
   private
      Pending, Stopped : Boolean := False;
      --  Request retained until superseded or cancelled.
      Latest : Job;
      --  Published result for the active drag.
      Shown : Result;
   end Mailbox;

   --  Decode thumbnails up to 256 by 144 pixels. Call Cancel with Closing set before leaving scope.
   --  Bus belongs to the window and must remain valid until the worker exits.
   task type Worker (Bus : not null access Mailbox) is
      pragma Storage_Size (8 * 1024 * 1024);
   end Worker;
end Movies.Previews;
