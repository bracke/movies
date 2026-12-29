# Local state

Window size is stored in logical coordinates on normal exit. Fullscreen uses the dimensions saved on entry. Restore accepts width 320–7680 and height 240–4320 together. Missing or out-of-range dimensions use 960 by 600. Placement is left to the window manager. Named audio outputs accept up to 255 ASCII letters, digits, dots, underscores or hyphens.

The directory is the movies child of Hostkit's configuration directory. Initialization requires a private directory and a nonblocking exclusive writer.lock. A competing instance can still play media. Each commit creates an exclusive temporary file in that directory, writes and syncs it, closes it, replaces the target and requests directory synchronization.

settings.toml is limited to 1 MiB and nesting depth four. The first two keys are required. Older schema 1 files without the other keys use the defaults below.

    schema = 1
    remember = false
    volume = 100
    muted = false
    output_id = ""
    window_width = 960
    window_height = 600
    recent_limit = 50
    seek_seconds = 5
    theme = 0
    icon_theme = 0
    zoom = 0
    backdrop = 0
    font = 0
    size = 100
    ink = 0
    box = 0
    delay_ms = 0
    remaining = 0
    resume_enabled = 1
    restore_tabs = 0
    hide_seconds = 3
    audio_language = 0
    text_language = 0
    auto_captions = 0
    capture_captions = 0
    autoplay = 1
    default_repeat = 0
    retention_days = 0
    interface_scale = 100
    locale = 0
    default_speed = 4
    default_rotation = 0
    balance = 0
    audio_delay = 0
    preserve_pitch = 1
    frame_mib = 8
    subtitle_kib = 4096
    queue_frames = 32
    drop_late = 1

Ctrl+, edits these choices in the player. The following lists give integer codes in order starting at zero.

| Key | Values |
|---|---|
| interface_scale | 100–200 percent, clamped to keep 240 by 180 logical pixels visible |
| locale | system, then English, Danish, German, Arabic, Spanish, Persian, Finnish, French, Hebrew, Italian, Norwegian Bokmål, Dutch, Portuguese, Swedish, Urdu and Yiddish |
| default_speed | indices 1–8 for 0.25×, 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2×, 4× |
| default_rotation | clockwise quarter turns, 0–3 |
| balance | −100 left through 100 right |
| audio_delay | −500 to 500 ms |
| restore_tabs | 0 off, 1 restore queues when recording is enabled |
| preserve_pitch, drop_late | 0 off, 1 on |
| frame_mib | 1–8 multiples of 1,048,576 pixels |
| subtitle_kib | 64–4096 KiB |
| queue_frames | 1–32 frames maximum, three requested at normal speed and zero delay |
| theme | dark, light, high contrast |
| icon_theme | 0 basic, 1 high contrast |
| zoom | fit, 1×, 2×, 3×, 4×, fill |
| backdrop | canvas, pane, toolbar |
| font | source, sans, serif, monospace |
| size | 50–250 percent |
| ink | source, white, yellow, cyan |
| box | source, translucent, black |
| delay_ms | −10000 to 10000 milliseconds |
| remaining | duration, remaining time |
| resume_enabled | off, on when history is enabled |
| hide_seconds | 0 disables fullscreen hiding, 1–60 seconds otherwise |
| audio_language, text_language | automatic, then the same codes 1–16 as locale |
| auto_captions | off, on for embedded text only |
| capture_captions | off by default, on includes visible captions in PNG exports |
| autoplay | 0 prepares the first frame, 1 starts playback unless --paused was supplied |
| default_repeat | 0 once, 1 repeat item, 2 repeat queue |
| retention_days | 0 disables expiry, 1–365 limits age by the UTC save time |

Volume is an integer from 0 to 100. Mute and remember are booleans. The recent limit is 1–50 entries. With history enabled, the application enforces both age and count on startup, configuration changes and new records. Enabling an age limit removes older entries without a save timestamp too. Disabling history suspends pruning. The seek interval is 1–600 seconds. Wrong types and out-of-range settings disable preference writes and restore safe defaults. Unknown keys are discarded when a valid document is rewritten.

Shortcut assignments use optional string keys named `key_` followed by the lowercase Movies.Settings.Shortcut name. For example, `key_open_file = "E"` assigns E to Open. Each value is a GLFW key name with optional prefixes in the order `Ctrl+Shift+Alt+Super+`. For example `Ctrl+Alt+E` is a distinct binding from `E`. Printable keys, Delete, arrows, Page Up, Page Down, Home, End, modified Tab, F2 and F4–F12 are available. The complete map must be unique. A conflicting or reserved key prevents settings writes. F1, F3, focus traversal, dialog controls and modified screenshot and chapter shortcuts remain available. The keys for digits and comma can also be stored literally. When loading an older file without key_settings_panel, Movies upgrades unchanged defaults to the Files bindings if the destination chord is free. Explicit overrides take priority. When a new tab default is already assigned, Movies selects a free chord for the new command.

history.json is UTF-8. Its limit is 4 MiB and nesting depth five. A new list is empty.

    {"schema":1,"recent":[]}

Schema 1 accepts an optional second array named `resume`. The `recent` array holds the visible list up to the configured count of 1–50. Older records move into `resume`. Both arrays together hold up to 500 entries. A successful reopen promotes an older record. Expiry and explicit clearing apply to both arrays. The arrays share one atomic write and a single file size limit. Existing files containing only `recent` still load.

The Settings switch for recording changes the existing `remember` boolean. Clear history on save is a one-time command. Neither control adds another persistent numeric key.

The newest record comes first. Each record contains path (absolute path up to 4096 bytes), revision (opaque Hostkit identity and size/time fields up to 256 bytes) and ns (nonnegative integer, zero means start over). Optional numeric fields video, audio and subtitle carry container track IDs. Missing or zero IDs leave normal track selection in effect. Reopening from recent history checks each ID against supported tracks and never reloads an external subtitle file. The saved_at field is UTC seconds since 1970. During active playback, the worker checkpoints a published frame at most once per 30 seconds in addition to recording at replacement or orderly close. A saved position applies only to the same path and revision. Metadata alone cannot prove unchanged contents.

A successful open with history enabled updates the recent list immediately. Opening paused keeps a matching resume position and track choices. The history writer alone updates the taskbar. KDE receives new accesses through Activity Manager under the movies desktop ID and controls its own ranking and retention. Clearing or turning off history requests removal for that ID across activities. Other desktops receive up to ten recent movies and their distinct folders. On Linux, Hostkit writes launcher actions in the user applications directory when a system launcher exists. These actions contain full paths. An existing user-authored launcher is preserved.

History is opt-in. H changes recording and resume, C clears the records, and J opens a list of recent files. Turning history off retains prior records. Clear before disabling to erase them. A newer schema or malformed document inhibits writes to that document. To reset manually, close all instances, back up the directory and move the two documents aside. Screenshots are independent files.

## Movie tab sessions

Enable both `remember` and `restore_tabs` before opening additional windows. The history owner
saves its window in `tabs.v1`. Secondary windows save `tabs-N.v1` using their registered numbers
from 1 through 16. The owner starts the saved windows on an empty launch unless `--no-resume` is
set. Playback starts paused. A child receives only its window number via `--restore-window=N`.
Disabling either preference removes all session files. Clearing history also discards closed tabs
and excludes the currently open movies from the next session save. A separate `session.lock`
serializes secondary saves and erasure. Removing `session.key` invalidates pending writes from
windows opened before a clear or opt-out.

The document uses UTF-8 lines terminated by LF. The first four lines contain `Movies 2`, the open
tab count, the one-based active index and the number of recently closed tabs. Open queues come first,
then closed queues from oldest to newest. Each closed queue starts with its former one-based tab
position. Readers also accept `Movies 1`, which omits positions and reopens closed tabs at the end.
Sessions hold up to 4,096 open queues and 25 closed queues per window to bound parser allocations.
A zero item count represents an empty tab. A nonempty
queue includes the current index, source revision, position in nanoseconds, speed in quarter units,
repeat mode, clockwise quarter turns and the selected video, audio and text track indices. An
optional `external` marker introduces a subtitle path and its revision. Caption visibility comes
next, followed by the queue's absolute paths in order. A restored source or subtitle must match
its saved revision. Media and subtitle contents are never embedded. The size limit is 4 MiB.

Window transfers use this format for a single queue, preceded by a transfer identifier. See
[local media boundaries](SECURITY.md) for directory ownership, temporary files and cleanup.
