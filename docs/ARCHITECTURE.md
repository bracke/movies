# Playback architecture

Movies_Main parses options before constructing a window. Movies.GUI owns GLFW, Guikit, fonts, focus and Vulkan. It sends commands to one Movies.Playback.Controller task and displays the newest immutable View. The same dispatcher handles transport clicks and keyboard requests. Accessibility activation routes to the focused transport command.

The controller owns the active queue, state store and a single Videolib.Players.Player. A candidate is inspected and a frame decoded before replacing playback. Failed preparation preserves the previous view. Preparing a paused file does not start audio. Ready-state navigation uses a short-lived silent navigator or thumbnail reader. On play, Videolib applies the saved position, output ID, audio track and gain before output. Videolib owns scheduling, decoding and the device clock. A controller call to Apply waits for the playback task to process the requested change. The window remains independent of this wait.

Each queue insertion receives a new monotonic ID even when two paths are equal. The controller publishes queue snapshots on structural changes. The picker sends a selected ID back to the controller, which resolves it against the current order. An absent ID cannot open, reorder or remove an unrelated entry. Edits to inactive items adjust the active index while preserving the playing occurrence. Chapter navigation uses the earliest 128 distinct valid marks in timestamp order. Unknown, negative and out-of-duration timestamps are ignored.

The toolbar, transport bar, right-click menus, searchable command palette and remapping panel share the shortcut table. The GUI uses Guikit toolbar button geometry, widgets and glyphs and Guikit.Palette for ranked search. Menu drawing, pointer selection and assistive actions use the same visible rows. A queue context menu retains the clicked occurrence ID independently of the active item. The physical key map is validated as a whole before publication. Pointer actions, dialog controls and accessibility activation use the original command identities. Keyboard binding changes never change the meaning of a toolbar button.

Each successful open advances the session. A generation records discontinuities within a session, including acknowledged pause, resume, device switch, seek, track change, rate change, repeat and stop. Each transition clears the sampled audio timestamp. Commands from a previous session are rejected. Only captures and absolute seeks require a matching presentation generation. Relative seeks, rate steps and volume steps use the latest controller state. The channel coalesces adjacent absolute seeks. Stop, close and quit cancel outstanding preparation and discard queued transport work. Queue capacity is 64 ordinary commands. Previews own a separate single-slot mailbox, retain the input stamp, and replace the cancellation token whenever the requested position changes.

For ordinary playback Videolib renders into a Guikit buffer during its synchronous fill callback. Parallel workers write disjoint rows before the buffer is published. Rotation and caption compositing use an intermediate image. Text overlays have a separate presentation copy. Screenshot export retains the clean frame or the displayed overlay when the picker opens. The controller checks the source and seek generation before releasing one retained image to a dedicated PNG worker. An unfinished export occupies the only slot. The worker passes the confirmed revision to the PNG exporter. Hostkit performs exclusive moves for staging the original, publishing the new file and restoring the original on failure. The preview uses the icon atlas while the main picture has its own texture. Guikit retires previous submissions before overwriting staging or releasing the texture. A reused allocation skips upload.

Directory scans run on a separate worker. The mailbox discards a pending or completed listing when the user requests another folder. The worker checks cancellation between entries. A blocked filesystem operation can still delay shutdown. The window thread classifies a typed path before choosing between navigation and opening a file.

Movies.Viewport places an already aspect-corrected and oriented frame in the drawable area. Integer products select the limiting dimension. Rounding happens once on the other dimension. Only fill and fixed scales can extend past the clip.

Each thumbnail worker maintains a 32-slot ring of in-memory RGBA images. Keys include the path, revision, session, generation, video track, rotation and requested nanoseconds. A change to anything except the timestamp clears the ring. A hit still requires the source revision to match. Thumbnails without a revision bypass storage. A separate reader receives the selected track and cancellation token before opening. Cancelling a drag consumes its pending mouse release.

The media worker starts the no-output timer when the player opens and resets it after a successful transport transition. A slow file open therefore cannot consume the audio startup allowance. Videolib copies commands before execution and bounds the acknowledgement wait. The output watchdog reports a stalled worker. The window wakes on a coalesced frame or state change, polls input at least once per 8 ms wait during playback and uses native timed waits while paused.

Movies keeps the clean source picture for zoom geometry and capture. For small pictures with active cues, the renderer enlarges a separate picture toward 1280×720 using Imagelib before painting. Fullscreen layout reserves room for visible controls while captions are enabled. Videolib supplies the active plain text, including overlapping cues, limited to 4,096 bytes at a UTF-8 boundary. The inspector reads a snapshot and Ctrl+S explicitly announces the text. Cue changes alone do not request speech.

## Command palette

Movies uses the same `Guikit.Command_Palette` overlay as Files. It occupies 80% of each window
dimension and keeps its position as results change. Movies ranks localized labels, descriptions,
command identifiers and shortcuts with `Guikit.Palette` and Unicode case folding. The overlay
receives the ranked list with its own filtering disabled. Pointer hit testing and
keyboard paging use the same Guikit row geometry as rendering. Accessibility exposes the dialog,
heading, search field, result list, selection, availability and close button.

## Tabs and windows

Each window runs in a separate process with one playback controller and one player. The controller
keeps the active queue in the player session and stores inactive queues in a dynamically sized vector.
Switching tabs stops playback and saves the previous tab's position, track choices, external subtitle
reference, speed, repeat mode and rotation. Inactive tabs retain no running decoder or frame buffers.
When a tab becomes active, the controller checks the source revision before preparing a frame.
Playback resumes on user input. Reordering keeps the active queue selected. Closing records the former
index so reopening can insert the queue at that position, or at the end if the strip has shrunk.
Each window keeps up to 25 recently closed tabs.

### Moving a tab between processes

Each of the 16 registration slots has its own directory and exclusive writer lock. The GUI publishes
window bounds, focus time and transfer state in `window.v1`. Peers ignore registrations with no live
writer. During a drag, the source chooses the most recently focused window under the pointer and
sends the horizontal position as a fraction of its width. The destination maps that fraction to its
visible strip and draws a gold line at the insertion point.

The source publishes a single queue in `offer.v1`. Detaching launches another process with a transfer
identifier. The receiving controller validates the queue and acknowledges a successful import with
the same identifier. Only then does the sender remove its copy. A 15-second timeout cancels the offer
and leaves the original tab available. See [transfer privacy](SECURITY.md) for cleanup after a crash.

### Restoring a session

The history owner manages preferences and recent files. Secondary windows read those preferences
when they start. With both history and restoration enabled, each registered window saves its own
queues. A separate lock serializes secondary saves with history erasure. Clearing history or opting
out invalidates the session key so a late save cannot recreate the cleared queues.

On an empty launch with resume enabled, the owner starts a process for each saved secondary window
whose slot is free. Each process restores its active tab paused. The [session format](STATE_FORMAT.md#movie-tab-sessions)
describes the size limits, revision checks and compatibility with earlier saves.

## Settings and desktop acknowledgements

The controller keeps explicit still navigation separate from a saved bookmark. Clearing history or disabling resume invalidates the bookmark. A failed audio change restores the prior tuning in the draft and allows privacy settings to proceed. An explicit settings save returns its own result to the dialog. Only success closes it.

The KDE sender processes removal, folder and movie messages in order on a worker task. Each message gets up to three bounded attempts. An unacknowledged removal remains pending for the next update and shutdown. Hostkit desktop actions still run on the window thread.
