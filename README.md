# Movies

Movies is a development build of a local Ada 2022 video player. Videolib owns decoding, sound output and the playback clock. Guikit presents the frames with Vulkan. No platform has passed release verification. See the [release report](docs/RELEASE_REPORT.md) for verified results and open checks.

## Development downloads

Open a successful native build in [Verify Movies](https://github.com/bracke/movies/actions/workflows/verify.yml) and download the `movies-<OS>-<architecture>-<commit>` artifact. Extract the downloaded ZIP first.

| System | Formats |
|---|---|
| Linux x86-64 | AppImage, tar.gz, DEB and RPM |
| Windows | Portable ZIP and setup EXE |
| macOS Intel and Apple Silicon | Movies.app in a DMG and tar.gz |

Development filenames include the commit time in UTC and the first 12 characters of the commit ID.
Check the extracted files with `sha256sum -c SHA256SUMS-*` on Linux or `shasum -a 256 -c SHA256SUMS-*` on macOS.
On Windows, compare `Get-FileHash movies-*` in PowerShell with the included SHA256SUMS file.

For the Linux AppImage, run `chmod +x movies-*.AppImage` and then `./movies-*.AppImage` in the extracted directory. Use `--appimage-extract-and-run` if FUSE is unavailable. The AppImage bundles GLFW. It needs a compatible Linux desktop, Vulkan loader and driver, fonts and a PulseAudio-compatible audio service.

## Build and run

Use Alire, GPRbuild, GLFW and Vulkan. Prepare the sibling checkouts and three integration patches
in the [dependency audit](docs/DEPENDENCIES.md). The checked-in manifests pin GNAT Native 15.2.1
for Linux x86-64, Windows x86-64 and Intel macOS.

**Apple Silicon** uses GNAT Native 15.3.1 in CI. To reproduce it, start with a disposable copy
of Movies and its dependencies. Install the macOS libraries and follow the
[preparation action](.github/actions/prepare/action.yml) to select the ARM64 toolchain and change
the exact 15.2.1 pins to 15.3.1 in that copy before running Alire. Leave shared checkouts unchanged.

From the Movies directory run

    alr -n update
    alr -n --chdir=tests update
    alr -n --chdir=tools update
    alr build --validation
    bin/movies --paused -- /path/to/film.mkv

Start without arguments for the empty window. Drop local files or press O to browse. In the picker use the arrow keys and Enter, click a row, or type or paste a path. Ctrl-click or Ctrl+Space toggles a file. Shift-click selects a range and Ctrl+A selects files up to the queue limit. Ctrl+Shift+A clears the selection and Ctrl+I inverts it. Ctrl+L focuses path entry, Alt+Up opens the parent folder and Ctrl+R or F5 refreshes the listing. Enter or a click on the header submits the selection in directory order. Escape cancels. The picker lists up to 1,024 entries from the selected directory. A trailing filename extension does not determine the decoder.

## Movie tabs

Click **+** or press **Ctrl+T** to create a tab. Use **Ctrl+Shift+O** to browse for a movie in a new tab. In the file picker, queue or recent list, **Ctrl+Enter** opens the selected movie in a new tab. The queue also offers this action on right-click. Drop files onto a tab to open them there.

You can keep opening tabs as long as memory permits. Each tab keeps its own queue, repeat mode, playback speed, rotation and track choices. Switching stops output and releases the previous player. Return to a seekable movie to see its saved frame and press **Space** to continue. Sources without seeking restart at the beginning. Volume and settings apply across the window.

Drag a tab along the strip to reorder it. Drag it out to create another window, or onto another Movies window to move it there. A gold line marks the insertion point in the destination. If windows overlap, the most recently focused destination wins. The source keeps the tab until the receiving window confirms the transfer. Each window runs its own player. Movies reattaches external subtitle files when their paths and revisions still match.

Hover over a tab to see its path. Scroll the strip with the mouse wheel or arrows. Middle-click or click **×** to close. Closing the last tab leaves an empty window. Right-click a tab for the close, reopen and move actions. Repeat **Ctrl+Shift+T** to reopen up to 25 closed tabs at their previous positions. Use **Ctrl+P** to find tab commands and **F3** to customize shortcuts.

To restore tabs on startup, enable **Remember history** and **Restore tabs with history** in Settings. Each registered window saves its open and recently closed tabs on exit. Restoration supports up to 16 windows and 4,096 open tabs or 4 MiB per window, whichever limit is reached first. Start Movies without a file to restore them. Nothing starts playing automatically. Clearing history discards the saved session and closed tabs. Disabling restoration deletes the saved session.

## Languages

Press Ctrl+, to choose the interface language and independent preferences for audio and subtitles.
Movies follows the system language by default and falls back to English for unsupported locales.
The 16 interface languages match Files. They are English, Danish, German, Arabic, Spanish, Persian, Finnish, French, Hebrew, Italian, Norwegian Bokmål, Dutch, Portuguese, Swedish, Urdu and Yiddish.
Arabic, Hebrew, Persian, Urdu and Yiddish use a right-to-left layout. Video keeps its original orientation.

## Controls

| Key | Action |
|---|---|
| O, A, Ctrl+W, Q | Open, append, close the active tab, quit |
| Ctrl+T, Ctrl+Shift+T | New tab, reopen last closed tab |
| Ctrl+Shift+O, Ctrl+Shift+N | Open in new tab, move tab to new window |
| Ctrl+Alt+W, Ctrl+Alt+R | Close other tabs, close tabs to the right |
| Ctrl+Tab or Ctrl+Page Down | Next tab, wrapping to the first |
| Ctrl+Shift+Tab or Ctrl+Page Up | Previous tab, wrapping to the last |
| Space, X, Home | Play or pause, stop, seek to start |
| Left / Right | Seek five seconds by default. Shift changes the interval to 30 seconds. Ctrl jumps to a numeric chapter. |
| Comma / period | Previous or next frame when prepared or paused |
| B, N, V | Previous item, next item, browse the full queue and select an occurrence |
| Up / Down, Delete | Reorder or remove the current queue occurrence |
| In the V list, Ctrl+Up / Ctrl+Down, Delete | Move or remove the highlighted occurrence without playing it |
| R | Cycle through play once, repeat current, repeat queue |
| −, =, M | Lower or raise volume by 5%, toggle mute |
| [ and ] | Step through 0.25×, 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2× and 4× |
| U, Y | Cycle through available audio or video tracks |
| D | Select a listed audio output with arrows and Enter or a click. An empty field selects the default. |
| S, K, L | Toggle captions, cycle embedded text tracks, load local SRT or WebVTT |
| Ctrl+S | Ask the screen reader to read the current subtitle. The information panel also shows a snapshot of the active text. |
| G | Rotate the picture and captions clockwise by 90° |
| Ctrl+P or F1 | Search and run commands by name or shortcut |
| Right-click, Menu key or Shift+F10 | Open actions for the pointer target or focused control |
| Ctrl+F1 | Show the version and supported container and codec pairs. Use --formats for profile details |
| F3 | Edit keyboard shortcuts |
| Ctrl+4 | Inspect metadata, choose a track or jump to a chapter |
| Ctrl+, | Edit display, subtitle, navigation and resume settings |
| F7, Z | Change theme, cycle fit, 1–4× zoom and cropped fill |
| F11, Escape | Toggle fullscreen, leave fullscreen |
| P or Ctrl+Shift+S | Save the frame shown when the picker opened as a PNG. For an existing PNG, confirm Replace with F4 or press Escape to cancel. See [recovery after a conflict](docs/SECURITY.md). Settings can include captions. Controls are always excluded |
| H, J, C | Toggle history, browse recent files, clear history |
| Tab, Shift+Tab, Enter | Move focus and activate a transport button |

The top toolbar has Open, Add, Queue, Save PNG and Media details on the left, with Settings and Close tab on the right. Hover a button to see its action and current shortcut. The timeline and a single row of playback, speed, volume, subtitle and fullscreen controls sit below the picture.

Right-click the picture, timeline, toolbar, playback buttons or a queue entry for actions specific to that target. The Menu key and Shift+F10 open the same actions for the focused control. Escape or a click outside dismisses the popup. Use the mouse wheel, arrows, Home, End or Page Up and Page Down to navigate. Enter or a click runs an available action.

**Ctrl+P** or **F1** opens the command palette. Search by name, description, command ID or shortcut.
Use the mouse wheel, arrow keys, Page Up or Page Down to move the highlight. Home and End jump
to the first and last results. Press Enter or click a row to run the command. Dimmed commands
are unavailable in the current playback state. Ctrl+Backspace removes a word. Escape or the
close button dismisses the palette. P alone saves a screenshot.

Press F3 to edit shortcuts. Select an action with Enter or a click, then press the new key with any combination of Ctrl, Shift, Alt and Super. System shortcuts can be intercepted by the desktop. Conflicts show the action already using the key. Escape cancels capture or discards the draft, Home restores defaults and Ctrl+S or F3 saves. The table above lists defaults.

In the queue use the same navigation keys and Enter to choose an entry. Each occurrence keeps its identity when reordered, even for repeated copies of one path.

In the inspector use Up, Down, Tab or Page Up and Page Down to browse. Home returns to the first row. Enter or a click activates an available track or chapter. An asterisk marks a selected track. Press Ctrl+4 or Escape to close.

In fullscreen the controls overlay the picture. While playing, controls and pointer hide after three seconds of inactivity. Move the pointer or press a key to bring them back. Focused controls stay visible. Set the delay to zero in Settings to disable hiding.

Preferred audio and subtitle languages take effect at playback start. Movies picks a matching default track, then another match, then the container default or the first available track. Automatic captions use embedded text only. Open an external file explicitly. Toggling captions off and on restores that script until you select another source or stop playback. On small videos Movies enlarges the picture before drawing captions for legibility. Clean screenshots retain the original resolution. Screenshots with captions use the displayed picture.

In the inspector (Ctrl+4), right-click a track or chapter to select it or jump to it. Right-click any row to copy it, or use Ctrl+C. Shift+F10 opens the same actions for the focused row. The inspector reports the decoded queue depth, speaker positions where available and stream profile data supplied by Videolib. A question mark means the source or decoder supplied no value.

Press `Ctrl+,` to open Settings. The last three rows let you choose Basic or High Contrast icons, enable history, and clear history on save. From the first row, press Up to reach the last row. Icon contrast is independent of the window color theme. Clear history on save is a one-time action. Press Escape to discard the draft or Ctrl+S to apply it.

In settings, move with Up, Down or Tab. Change a value with Left, Right or a click. Space toggles switches or advances a choice. Ctrl+Tab and Ctrl+Shift+Tab switch between settings and shortcuts. Home resets the draft, Ctrl+S or Enter applies it and Escape cancels. Positive subtitle delay displays text later. Font, size, color and background overrides apply to text subtitles. History recording still requires explicit opt-in.

When you remove the active item, Movies prepares the neighboring item and starts it only if playback was already running. A failed preparation keeps the current queue intact.

Use Tab and Shift+Tab to focus playback controls and Enter to activate a button. The timeline exposes its current position and duration to assistive technology. Left and Right seek by the configured interval.

Drag the timeline to preview frames and release to commit. Escape or focus loss cancels the drag. Previews follow the selected video track and rotation. Unknown duration disables percentage navigation. The time after the arrow shows the request. The main time is the frame timestamp. Playing and paused seeks ask Videolib for the first frame at or after the target. Prepared stills use its thumbnail policy. Volume, mute, rate and track controls are available while playing or paused, subject to the source capabilities. Volume and mute persist across queue items and are saved when private settings storage is available. Speed returns to the configured default when playback stops or another item opens.

Settings also sets interface scale and language, default rotation and speed, late-frame handling and media limits. Playback uses the new defaults and limits on the next open. Audio balance, pitch preservation and audio delay can change during seekable playback. A positive delay makes sound arrive later than the picture.

Settings lets you disable autoplay, select the initial repeat mode and set a maximum history age of 1–365 days. An age of zero keeps entries until they exceed the count limit or you clear them. The R shortcut changes repeat mode for the current queue.

Right-click the taskbar or Dock icon and choose **Movies homepage** to open the project's GitHub page in your default browser. The same action is available with `movies --homepage`.

Right-click the taskbar or Dock icon and choose New Window to open another player. Only the window holding the history lock updates saved preferences and recent items. On macOS, opening one or more files through Finder or dropping them on the Dock icon opens the first and queues the rest.

Right-click the taskbar icon to reopen recent movies or browse their folders. Press H to enable history first. KDE manages these items through its Activity Manager. Movies retries failed updates and displays a warning if KDE does not acknowledge them. Other supported desktops use launcher actions, a jump list or the Dock menu. Selecting a folder opens the file picker there. A single folder passed on the command line works the same way.

With history enabled, Movies keeps up to 500 playback records. Reducing the recent list to a few entries hides the others from that list. Reopening an older file directly can still restore its position and tracks. Clearing history erases both lists and discards any pending resume position. A position you selected manually stays in effect.

History starts disabled. Enabling it shares successful opens and their parent folders with the desktop, including movies opened paused. Press C to clear local and desktop history. Turning history off removes desktop entries and keeps local records for later. When enabled, closing or replacing playback saves its last observed frame position. Completed and stopped items restart from the beginning. Use `--no-resume` to ignore saved positions. Clearing history leaves the current movie out of history until another open or an explicit change to the preference. See [state storage](docs/STATE_FORMAT.md).

If Videolib reports no device output for half a second after opening an audio-bearing source, Movies asks whether to continue silently. Very short clips can finish before this check. Press D during audible seekable playback to choose an output. The Windows and macOS device selectors still need native verification. Movies saves the name after the switch succeeds and requests it before playback of subsequent files. D then Enter with an empty field clears the preference, including when a saved device is unavailable. Reopen the file after clearing an unavailable device. The inspector shows the requested output and, when available, the sampled audio position minus the frame timestamp. The display path allows up to 8,192 pixels per side and 8,388,608 pixels per frame. [Release status](docs/RELEASE_REPORT.md) lists the other gaps.

See [tests](docs/TESTING.md), [formats](docs/FORMAT_SUPPORT.md) and [implementation progress](docs/TASK_STATUS.md).
