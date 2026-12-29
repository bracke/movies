--  @summary
--  Desktop actions and recent movie notifications.

private with Ada.Strings.Unbounded;
with Hostkit.App_Tasks;
with Movies.Playback;

package Movies.Taskbar is
   --  Own one menu per window and call Refresh on the window thread. The delivery task serializes
   --  KDE activity messages. Drain pending notifications before closing the window and inspect Failed
   --  for an unacknowledged update. Preparing an update alone performs no desktop I/O.

   --  One window's last published menu.
   type Menu is limited private;
   --  Check for a responsive KDE activity service before the first open.
   --  @param State Menu for this window.
   procedure Connect (State : in out Menu);
   --  Set the desktop identity after configuring GLFW window hints.
   procedure Name_Window;
   --  Build launch actions without changing the desktop menu.
   --  @param Items Recent movie paths, newest first.
   --  @return Launch actions with each containing folder offered once.
   function Actions (Items : Playback.Queues.Vector) return Hostkit.App_Tasks.Task_Vectors.Vector;
   --  Native actions and KDE notifications for one desktop update.
   --  @field Replace Whether to replace the native actions.
   --  @field Recent Local desktop actions.
   --  @field Clear Arguments for a Movies-only removal.
   --  @field Folder Arguments for the movie's containing folder.
   --  @field Movie Arguments for a successful open.
   type Update is record
      Replace : Boolean := False;
      Recent : Hostkit.App_Tasks.Task_Vectors.Vector;
      Clear, Folder, Movie : Hostkit.String_Vectors.Vector;
   end record;
   --  Prepare a desktop update without contacting the session bus.
   --  @param State Last publication for this window.
   --  @param Items Recent movie paths.
   --  @param KDE Use the desktop's native activity records.
   --  @param Forget Remove prior desktop records.
   --  @param Accessed The first movie was just opened.
   --  @return Only the changes needed by this desktop.
   function Prepare
     (State : in out Menu; Items : Playback.Queues.Vector; KDE, Forget, Accessed : Boolean) return Update;
   --  Update the native menu from the window thread.
   --  @param State Last publication for this window.
   --  @param Bus Controller mailbox.
   --  @param Drain Wait for outstanding desktop notifications during shutdown.
   procedure Refresh (State : in out Menu; Bus : in out Playback.Channel; Drain : Boolean := False);
   --  Inspect the last notification outcome after a refresh.
   --  @param State Desktop notification state.
   --  @return True when the desktop has not acknowledged a history update.
   function Failed (State : Menu) return Boolean;
   --  Read the next native selection on the window thread.
   --  @return Local path selected from the Dock, or empty when none was chosen.
   function Chosen return String;
   --  One serialized desktop bus sender per menu.
   task type Delivery is
      --  Accept one update at a time and report whether all requested desktop operations succeeded.

      --  Copy one update for delivery. Collect its result before submitting another.
      --  @param Changes Activity Manager messages, in removal then access order.
      entry Submit (Changes : Update);
      --  Wait for the submitted update to finish.
      --  @param Success The desktop acknowledged all messages.
      entry Result (Success : out Boolean);
   end Delivery;
private
   type Menu is limited record
      Sender : Delivery;
      KDE, Waiting, Error, Retry_Clear : Boolean := False;
      Program : Ada.Strings.Unbounded.Unbounded_String;
      Ready : Boolean := False;
      Last : Playback.Queues.Vector;
   end record;
end Movies.Taskbar;
