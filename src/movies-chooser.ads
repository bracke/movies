--  @summary
--  Local directory and audio output picker.

with Ada.Containers.Indefinite_Vectors;
with Ada.Strings.Unbounded;

package Movies.Chooser is
   --  List one directory or the available audio devices without blocking the window.
   --  A window owns its mailbox and worker. Each request cancels any older scan and replaces its result.
   --  Poll transfers the completed rows to the caller. Cancel with Closing set before releasing the mailbox.

   --  Check path syntax without opening the source or resolving links.
   --  @param Value UTF-8 path of 1 to 4,096 bytes with no controls or network prefix.
   --  @return Whether this path can be used in the picker.
   function Allowed (Value : String) return Boolean;
   --  Picker labels in display order.
   package Names is new Ada.Containers.Indefinite_Vectors (Positive, String);
   --  One scan result.
   --  @field Folder Scanned directory.
   --  @field Rows Selectable entries.
   --  @field Selected Highlighted index or zero.
   --  @field Partial Scan was incomplete.
   type Listing is record
      Folder : Ada.Strings.Unbounded.Unbounded_String;
      Rows : Names.Vector;
      Selected : Natural := 0;
      Partial : Boolean := False;
   end record;
   --  One directory request and one result. A new request supersedes both.
   --  @field Name Directory waiting for a scan.
   --  @field Result Last completed listing.
   protected type Mailbox is
      --  Transfer the newest scan between a single worker and the window. Poll never waits for Take.

      --  Replace an outstanding scan. Overlong requests cancel prior work without starting a scan.
      --  @param Folder Local directory to enumerate. Empty uses the working directory.
      --  @param Outputs Request device IDs instead of directory entries.
      procedure Request (Folder : String; Outputs : Boolean := False);
      --  Discard pending work.
      --  @param Closing Shut down the worker permanently when true.
      procedure Cancel (Closing : Boolean := False);
      --  Transfer a finished scan without waiting.
      --  @param Item Updated only when a new listing is ready.
      --  @param Changed True after transferring a result.
      procedure Poll (Item : in out Listing; Changed : out Boolean);
      --  Wait for a directory or device request.
      --  @param Folder Requested directory for the sole worker.
      --  @param Done True at shutdown.
      --  @param Outputs True for audio enumeration.
      entry Take (Folder : out Ada.Strings.Unbounded.Unbounded_String; Done, Outputs : out Boolean);
      --  Check for cancellation between entries.
      --  @return True when the current scan should stop.
      function Cancelled return Boolean;
      --  Offer results to the window.
      --  @param Item Worker result. Moves its rows into the mailbox unless superseded.
      procedure Publish (Item : in out Listing);
   private
      Pending, Ready, Discard, Stopped, Devices : Boolean := False;
      --  Pending scan path.
      Name : Ada.Strings.Unbounded.Unbounded_String;
      --  Last directory or device listing.
      Result : Listing;
   end Mailbox;
   --  Enumerate on a dedicated task. Call Cancel (True) before scope exit.
   --  Bus belongs to the window and must remain valid until the worker exits.
   task type Worker (Bus : not null access Mailbox);
   --  Serve one window's directory and device requests. Keep Bus alive and call Cancel with Closing
   --  set to True before leaving the worker's scope.

   --  Scan up to 1,024 entries, excluding hidden names and links. Sort directories before files.
   --  A rejected path gives an empty listing. Directory errors or truncation set Partial.
   --  @param Item Replaced listing. No directory handle is retained.
   --  @param Folder Local directory to display. Empty uses the working directory.
   procedure Browse (Item : out Listing; Folder : String := "");
   --  Interpret a typed path or selected row.
   --  @param Item Current directory and highlighted row.
   --  @param Typed UTF-8 input or empty to accept the selection.
   --  @return Local path or empty for a missing selection or rejected name.
   function Resolve (Item : Listing; Typed : String) return String;
end Movies.Chooser;
