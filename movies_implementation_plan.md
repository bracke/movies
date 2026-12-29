# Movies — Technical specification and phased implementation plan

**Baseline:** 1.0, 2026-12-26  
**Crate / executable:** `movies`  
**Application title:** Movies  
**Language:** Ada 2022  
**Release target:** 0.1.0 — fully functional local audiovisual player  
**License:** MIT OR Apache-2.0 WITH LLVM-exception (proposed, following Books and Files)
**Platforms:** Linux, Windows and macOS; advertise only after platform validation.

## 1. Product and non-negotiable requirements

Movies is a desktop application for opening and watching local video files in place. It belongs to the same
application family as Books, Files and Archive. It is not a movie collection manager.

- Use the owner's `videolib` as the sole media playback engine; assume its native audiovisual integration
  with `audiolib` is implemented and available at project start. This is a planning assumption, not a claim
  that an actual upstream revision has been verified.
- A single V1 release target includes real audio output and synchronized audio and video playback.
  A silent video-only build is a development intermediate, not a releasable V1.
- Use `guikit` for the interface and rendering; follow Books and Files architecture, naming, configuration,
  keyboard, packaging, theme and accessibility conventions. Use the actual existing APIs.
- All project-owned executable code, generators, tests, and development tools shall be Ada 2022.
  Use Alire, GPRbuild, the pinned GNAT version, AUnit, GNATdoc, GNATprove and project_tools.
  Declarative manifests, build metadata, desktop resources, installer definitions and CI YAML are allowed.
  Existing approved native GUI/system interfaces and compiler/packaging tools are permitted. No separate
  scripting implementation or new third-party media decoder, external player, FFmpeg, GStreamer, VLC,
  subprocess decoder, platform codec or runtime codec plugin.
- Reuse functionality from owner crates; do not copy it or implement application-specific versions of
  demuxers, codecs, resamplers, audio devices, media scheduling, timing, subtitles or color conversion.
  Report an upstream gap with a minimal reproducer and contract; fix it in the owning project with the
  owner's approval. Do not silently substitute another dependency.
- Correctness, security and deterministic behavior precede performance. Keep runtime checks and contracts
  enabled in verified builds; justify any release profile difference and never disable checks merely to
  meet performance targets. Avoid Ada reserved words as identifiers; at most 120 characters per source
  line; GNATdoc comments for all public APIs including ownership, errors, state and bounds.
- All user-visible application text comes from messages/i18n catalogues, including errors, CLI help,
  accessible names and tooltips. Retain machine-readable error IDs independent of locale.
- Concurrency uses Ada tasks and protected objects, with explicit ownership, bounded queues and cooperative
  cancellation. Do not force task abort during normal operation.
- Preserve input files byte for byte. No automatic network access, active content, external resource
  resolution, DRM, movie catalog, scanning, managed media copies, or persistent search index.
- No video editing, capture, encoding/transcoding, streaming protocols, remote playback, media servers,
  advanced ASS styling or bitmap subtitle rendering unless separately approved and supported upstream.
- Explicitly requested screenshot export and explicit local subtitle files are allowed; never extract
  attachments automatically or open URLs embedded in content.

## 2. Scope and V1 feature contract

### 2.1 Open and navigate

- Open one or more local regular files from CLI, picker, drag/drop, recent files, desktop association.
  Folder drops and remote URLs are refused. Recognize actual contents rather than trusting extensions.
- Grow the tab list dynamically. Only the active tab can play. Each tab owns its queue,
  track choices, playback rate, rotation, repeat mode and seekable position. Inactive tabs retain no
  decoder, audio device or frame buffers. Returning prepares the movie for explicit playback.
- Provide a tab strip and Files shortcuts for new, close, reopen and cycling tabs. The tab context
  menu also closes other tabs or tabs to the right. Reopen 25 closed tabs in place.
- Support reordering, detaching and positioned transfers with a visible gap and focus ordering, targeted drops,
  middle-click close, scroll arrows, wheel navigation, path tooltips and opening a selection in a new tab.
  Expose tab actions through the command palette and shortcut settings.
- Restore all registered windows and queues only with history consent and explicit tab restoration enabled.
  Clear the saved session and recently closed tabs on history clear. Never autoplay a restored session.
- Open files in the active tab.
  Opening a single new file replaces the current playback after successful preparation. Failed open
  leaves the prior session usable if possible; otherwise show a recoverable error and truthful state.
- Queue supports add, remove, reorder, previous/next, repeat current or repeat queue. Duplicates are
  intentional separate occurrences. Queue does not own source files. Default no automatic history import.
- Inspect metadata, choose decodable tracks, honor explicit choices, otherwise select supported default
  video and preferred supported audio/subtitle language. Report unsupported and encrypted tracks.
- Chapter list and previous/next chapter where numeric timestamps are available; no chapter command if
  missing. Display title, tracks, duration, nominal frame rate if known, dimensions, aspect ratio, codec,
  profile, language, channel layout, sample rate, color metadata and warnings.

### 2.2 Playback

- Play, pause, stop, restart, end-of-stream, single frame forward/back while paused, relative/absolute seek.
  Use videolib's actual seek policy and report requested and actual presentation positions.
- Timeline supports keyboard, click/drag, elapsed / remaining time, optional chapter marks and bounded
  thumbnail previews; unknown duration is distinct from zero and disables percentage seek.
- Playback speed selection is rational and capability-gated (initial UI choices 0.25, 0.5, 0.75, 1, 1.25,
  1.5, 2, 4x only where audio/video integration supports them). Default 1x.
- Audio tracks, volume/mute, output device selection and hotplug handling, balance, preferred language,
  optional manual A/V offset and pitch preservation where upstream exposes and verifies the feature.
  Device and audio capability errors are explicit. If a silent track or unsupported codec is the only
  possibility, offer explicitly indicated silent playback; do not silently mute or pretend playback is
  synchronized. Supported normal audio files must play audibly by default.
- Seek, pause, stop, speed changes, track switches, loop and device changes flush or retime both streams
  under the same playback generation. No pre-seek audio or stale frames may appear.
- Window central viewport, original display aspect (including sample aspect and orientation), fit,
  original size, zoom, manual quarter-turn rotation, optional fill/crop, background color, fullscreen.
  Any stretching must be explicit, not default. Preserve playback position when resizing.
- Subtitle tracks from supported embedded text formats and manually opened local SRT/WebVTT. Toggle,
  choose track, font, size, color/background, offset where supported, and render text as inert Unicode
  with stable overlapping cue order. Unsupported styling/bitmap subtitles reported without fabrication.
- Screenshot of actual displayed video frame, independent of UI chrome; default PNG with aspect and
  orientation respected. Optional explicit subtitle inclusion if verified; otherwise omit subtitle switch.
  Use Imagelib.Encoding after verifying encoder support; no screenshot on stale or absent frame.
- Recent files, resume position and preferences, configurable retention and clear/reset controls; no
  media metadata database or thumbnail cache on disk. Resume only if identity/revision check succeeds.

## 3. Upstream inventory and implementation boundaries

The default-branch README, format matrix, playback/rendering/thumbnail specifications reviewed on
2026-12-25 described Videolib as currently supporting raw video, MJPEG, GIF, VP8, VP9 profile 0 and
FFV1 in specific container combinations. They described video-only playback and audio packet/clock
interfaces. For this plan, the owner explicitly directs us to assume later videolib integration with
audiolib is completed. Exact post-integration package names, calls and codec/device support must be
validated in M0. Do not copy obsolete calls or assume AAC, H.264, HEVC or AV1 support.

| Crate | Role and boundary |
|---|---|
| videolib | Sole media engine; discovery, demux/decode, playback clock, seeking, track selection, cues, RGBA |
| audiolib | Implemented dependency of videolib for native audio; direct Movies use only for verified necessary API gaps |
| guikit | GUI, input, window lifecycle, settings widgets, Vulkan textures, accessibility |
| hostkit | Host-specific file identities/paths, safe storage, integration and platform operations |
| imagelib | RGBA boundary, image transforms/encoding, screenshots; no duplicate video conversion |
| textrender, shaping | Unicode subtitle/UI text as exposed by the UI rendering path |
| a11y | Semantic tree, assistive technology through Guikit/Hostkit where appropriate |
| messages, i18n | Catalogues, localized formatting and text; no ad hoc translated strings |
| humanize | Locale-aware quantities and durations where suitable |
| tomllib, jsonlib | Small bounded settings/state; no media database |
| cryptolib | Identity digests if needed; avoid scanning large files just to open them |
| project_tools | Development tools, source checks, AUnit registration, coverage, packaging and reports |
| AUnit | Test crate only; no runtime linkage |
| ada_quality, quality_manager, improve | Existing external quality workflow and remediation; not runtime dependencies |

Use current Alire crate names, versions, transitive pins and approved GUI dependencies (Books and Files
currently use GNAT 15.2.1, df_vulkan and openglada_glfw). No arbitrary exact dependency constraints:
record reviewed revisions and use sibling pins during development, documented immutable dependency
revisions for release. No unapproved modifications to sibling repositories.

### 3.1 Format support policy

Generate application support documentation from the actual pinned videolib capability API and integration
test evidence. Detection, demuxing, decoding, audible playback and complete track support are separate.
Container support never implies every codec inside works. The baseline regression set must include the
actual verified raw Y4M/AVI/MOV, MJPEG, GIF, VP8/VP9 and FFV1 combinations, subject to current upstream
matrix; include audio-bearing fixtures for supported codecs/containers. A full player's release gate
requires at least verified audible playback of representative normal media with supported audio and video
on each claimed platform. If H.264 is not available, explicitly document the limitation and do not claim
general MP4 playback; broad AVC compatibility is an upstream goal rather than a Movies decoder task.
Release requires owner approval for any missing required real-world compatibility deemed a blocker in M0.
Platform audio output APIs are implemented through upstream crates, not new bindings in Movies.

## 4. Architecture

Four layers with acyclic dependency rules:

1. **Domain:** immutable IDs, app state, commands, capability/availability predicates, queue, settings and
   resume contracts, pure viewport geometry. No window, GPU or physical clock dependency.
2. **Services:** playback adapter, controller, presentation frames, media metadata, thumbnails,
   screenshots, persistence, platform services. Upstream APIs mapped once at their owning boundary.
3. **Presentation:** GUI composition, input routing, timeline, accessible nodes, texture management,
   subtitle overlay and diagnostics. Reads snapshots and emits commands; no file/decoder calls.
4. **Application:** constructs dependencies, event pump, startup, routing, shutdown, CLI, smoke modes.

Suggested Ada packages (rename/group to match verified sibling architecture in M0):
- Movies; Movies.Application; Movies.State; Movies.Commands; Movies.Commands.Executor;
  Movies.Capabilities; Movies.Diagnostics; Movies.CLI; Movies.Localization; Movies.Platform.
- Movies.Sessions; Movies.Playback; Movies.Playback.Controller; Movies.Playback.Workers;
  Movies.Playback.Frames; Movies.Playback.Queue; Movies.Playback.Audio;
  Movies.Playback.Subtitles; Movies.Playback.Thumbnails.
- Movies.GUI; Movies.GUI.Main_Window; Movies.GUI.Viewport; Movies.GUI.Timeline; Movies.GUI.Controls;
  Movies.GUI.Menus; Movies.GUI.Fullscreen; Movies.GUI.Media_Info; Movies.GUI.Queue;
  Movies.GUI.Settings; Movies.GUI.Accessibility.
- Movies.Settings; Movies.History; Movies.Resume; Movies.Keybindings; Movies.Screenshots.

### 4.1 Domain and command model

Single authoritative session state snapshot: session ID, generation, media identity, source capabilities,
selected tracks, engine state, actual presented PTS (known/unknown), duration, seekability, playback rate,
audio status/volume/mute/device, cue generation, frame presentation ID, requested pending operation, error
and measurements. Queue state is separate. GUI state holds focus, overlays, drag preview and layout, never
a second playback state machine. GUI values are projections; pending seek preview must not overwrite
actual position. Commands have stable IDs, typed validated arguments, availability predicate,
localized name/description, optional binding and execution result.

States map engine truth into Empty, Opening, Ready, Playing, Paused, Buffering, Seeking, Stopped, Ended,
Failed, Closing. Engine owns media transitions. Open and Close are application lifecycle states around the
engine. Legal commands depend on both actual state and capability. Examples:
- Play from Ready, Paused, Stopped and seekable Ended; Pause only while playing/buffering.
- Stop cancels queued playback operations, flushes audio, returns to start when seekable.
- Seek requires seekable input and representable time; scrubbing uses coalesced latest target.
- Step commands pause/flush audio first; backwards is an engine seek, not reverse decode.
- Change track/device/rate atomically validates support before commit; restore prior selection if
  possible, otherwise expose explicit failure state.
- Reopen increments session ID; timeline-moving operations increment generation. A result is accepted only
  if its session and applicable generation match. IDs cannot silently wrap into a live identity.

Commands: New_Tab, Select_Tab, Close_Tab, Reopen_Tab, Close_Others, Close_Right,
Open_Files, Close_Media, Quit, Play, Pause, Toggle_Play, Stop, Seek_To, Seek_By, Step_Forward,
Step_Backward, Set_Rate, Previous_Item, Next_Item, Queue_Add, Queue_Remove, Queue_Move, Set_Repeat,
Select_Video, Select_Audio, Select_Subtitles, Open_Subtitle, Clear_Subtitles, Set_Volume, Toggle_Mute,
Select_Device, Set_Balance, Set_Audio_Offset, Set_Subtitle_Offset, Toggle_Fullscreen, Set_Scaling,
Zoom_In, Zoom_Out, Rotate, Save_Screenshot, Show_Media_Info, Show_Queue, Show_Settings, Clear_History.
Capability-gate optional operations; never expose an enabled inert command.

### 4.2 Media adapter and audio ownership

Define an application-local adapter contract and fake implementation before writing GUI; concrete
adapter uses verified videolib APIs, not invented upstream signatures. Operations: Inspect/Open,
Play/Pause/Stop/Close, Seek, Step, Set_Rate, Select_Track, Set_Subtitles, audio controls,
Poll_Events and Acquire_Presentation_Frame, capability queries, metadata snapshot and accounting.
Results include machine code, detail, session/generation, effective values and whether an operation
completed or is pending. Carry extended upstream diagnostics without parsing human wording.

Videolib is authoritative for the monotonic media clock and actual audio-device position, decoding,
A/V synchronization, buffering and drop policy. Movies has no independently advancing playback clock.
GUI may interpolate a display-only cursor from a validated clock snapshot for responsiveness; clamp to
bounds and freeze on pause/buffering/discontinuity, and never use this estimate for persistence or seeks.
The adapter never selects an audio packet queue with no consumer. If upstream exposes audio clock
control to the caller, use its documented integrated audiolib consumer and generation acknowledgements.
Do not implement an extra audio pipeline in Movies. Volume normalization, resampling, rate and
device functions stay upstream. A/V offset semantics, units and pitch preservation must be documented
and tested if exposed. If no audio device is available, show an actionable error and allow user-approved
silent playback. Movie autoplay must never start unexpectedly on failed device selection.

### 4.3 Tasks, queues and cancellation

GUI task alone owns window/input/Vulkan resources and builds accessible trees. Controller Ada task
owns one active playback Session and serialized access to all engine commands, including Poll and event
drain. A videolib decoder/audio worker may exist internally. Asynchronous videolib commands can wait,
so GUI never calls those commands directly. GUI posts bounded commands and consumes immutable snapshots.
If open/seek/close cannot be cancelled by documented upstream mechanism, record an integration blocker.
Do not use Ada task abort, unbounded waits, asynchronous calls to a non-thread-safe session, or spin.

Use bounded protected request/result queues; do not do I/O, invoke callbacks or block while holding a
protected object. Snapshot progress and thumbnail requests coalesce; terminal failure, close and
acknowledgement events must not be dropped. Reserve control capacity for cancel/stop/quit; define
backpressure and queue-full user status. Drain engine events before retrying Need_Output. Pause on
temporary buffer exhaustion rather than declaring success. Distinguish stale generation from a real
decoder failure. Open cancellation, renderer teardown and engine Close must have observable completion.
A separate single thumbnail worker uses an independent reader/decoder with its own tighter limits,
file identity and generation; no concurrent seek of the active session. Persistence/export jobs likewise
bounded. GUI waits for task completion with progress, not an indefinite blocking callback.
Shutdown: stop accepting work; cancel jobs; close playback and audio; release queued/retained frames;
drain GPU fences and release textures; persist permitted state; join workers; destroy window.

### 4.4 Frame pipeline and GPU

Use videolib frame handles/leases exactly as documented. A controller transfers one due frame to a bounded
latest-presentation slot; replace and release old frames. Stale results never render. Convert with
Videolib.Rendering to straight RGBA; use Output_Size/Render_To or equivalent verified API to allocate
checked target size. Respect crop, sample aspect, orientation, range/color, progressive support and HDR
diagnostics; no false tone mapping. Scale for display only where appropriate. Screenshots derive from
the actual presented frame and rendering options, not future decode frames. Retain/release counts and
memory charged across conversion, upload, thumbnail, screenshot and decoder storage.

Current Guikit Vulkan uses a bounded icon texture for images (32 MiB atlas limit, staging separately).
Prove a bounded static image adapter first; before final release implement or reuse a generic Guikit
dynamic texture facility with independent texture path, stable identity, in-flight frame ownership,
fence-safe staging reuse, explicit destroy, clipping, scaling, resized texture replacement and budget
accounting. No separate Movies Vulkan renderer or foreign media library. Guikit owns the extension;
M0 identifies whether it already exists and M7 closes missing capability. Test repeated resolution
changes and swapchain recreation, device loss, minimized windows, HiDPI and quit while upload is in flight.
A texture failed to upload must not hide a successful engine frame as if it were presented; show
diagnostic and recover or pause. An unchanged frame should not be reuploaded just because controls redraw.

### 4.5 Bounds and failure handling

Proposed configurable initial limits (tighten against actual upstream maxima and reference hardware at M0):
- One active session, at most one candidate open, one thumbnail worker, one screenshot export.
- 64 ordinary queued commands plus reserved shutdown/stop capacity; latest-frame slot plus two
  in-flight uploads. Initial engine look-ahead three frames, subject to videolib limit.
- 256 MiB app-side CPU budget for converted frames, screenshot and thumbnails, and 128 MiB dynamic
  texture/staging budget (separate upstream decoder/audiolib budgets). Enforce combined high-water
  accounting, including candidate and thumbnail sessions. Hard bounds checked before multiplication.
- 32 timeline thumbnails max, 256x144 box, 8 MiB total cache, cache invalidated on file/track/format changes.
- Queue 1,000 entries, recent list 50, resume records 500; state file 4 MiB, settings file 1 MiB.
- Local paths/metadata/diagnostic lengths bounded by verified platform/API limits. No unbounded input
  or whole-file read; propagate Over_Limit, Cancelled, malformed and unsupported separately.
- Stress budgets are measurement targets, never guarantees of support at every resolution.

Do not disguise Program_Error or invariant failures as ordinary decode success. Handle expected IO,
unsupported format, invalid input, resource, audio-device and render errors at their boundaries; preserve
context, release resources, provide actionable localized UI. Maintain separate technical diagnostic details
and a user-facing short message. Omit full private paths from shared diagnostics by default.

## 5. Interface and interaction

Follow actual Books and Files menus, panel layout, command shortcuts, theme system and settings widgets.
Start on an empty view offering Open File and recent files (if history enabled). Use one clear title,
menu row, video viewport, optional side panel, timeline, transport row and status line. No catalog screen.
In fullscreen, controls overlay the viewport, hide after a configurable idle interval and reappear on
input/focus. Never hide a focused accessibility control or leave cursor hidden after exiting fullscreen.
Operate in native framebuffer coordinates while interpreting input in GUI logical coordinates.

- File: Open, Open Additional, Recent, Close, Save Screenshot, Quit.
- Playback: Play/Pause, Stop, previous/next item, relative seek, step, rate, repeat, chapters.
- Video: Track, fit/original/fill, zoom, rotation.
- Audio: Track, output device, mute, volume, balance and optional capability-dependent timing/pitch.
- Subtitles: Track, open local file, disable, offset, preferences.
- View: Fullscreen, media info, queue, settings, diagnostics.
- Help: About, supported media, shortcuts.
- Timeline: thumb position from actual engine time; while dragging show requested time and optional preview
  thumbnail; commit on release; latest-only coalescing for optional live scrub. Unknown duration uses no
  invented progress interval; keyboard-relative seek only when supported. Show pending/seek failure.
- Playback row: primary toggle, previous/next, skip, timeline, rate, volume/mute, subtitle button and fullscreen.
  Controls disabled with explanatory status when unsupported rather than present as functioning.
- Media info panel separates detected from supported codec, selected from alternate tracks, nominal from
  measured quantities and known from unknown duration. Show audio device and sync/buffer status.
- Subtitles use inert shaped text, preserve line breaks and stable order, wrap within safe margins,
  remain readable across themes and fullscreen; use guikit text rendering and fallback fonts. Clip only
  with visible truncation warning for adversarial oversized cues.
- Support keyboard-only operation, focus order and restoration, screen reader controls, slider range
  and current values, menu/track labels, non-spamming playback status updates, accessible cue text on demand.
  Do not announce every frame or every progress tick.

Default keybindings: Space play/pause; Left/Right seek +/-5s; Shift+Left/Right +/-30s; Ctrl+Left/Right
previous/next chapter; period/comma frame step; F fullscreen; Esc leave fullscreen or dismiss overlay;
M mute; S subtitles; Ctrl+O open; Ctrl+Shift+S screenshot; Ctrl+I info; Ctrl+Q quit.
Platform shortcuts follow existing application conventions; text input owns text editing keys.
All are configurable through validated command IDs; conflicts reported with deterministic resolution.

## 6. Persistence and CLI

Use the current platform path services from Hostkit and sibling settings pattern. No writing next to media
unless explicit screenshot export requested. Default configuration TOML, history/resume JSON. Schema version
1, exact field types/ranges and migrations documented before release. Store settings independently of
history; corrupt history cannot prevent playback. Unknown keys preserved only where upstream parser permits;
future versions not overwritten. Use private directories, bounded reads, exclusive temp file, flush,
atomic replace and coordinated multi-instance locking; stale lock and concurrent write recoverable.
Use existing Hostkit functions for host-specific operations; never invent Windows/POSIX emulation.

Settings groups (schema design, actual serialization documented in M12):
- general: theme, scale, locale, control visibility/fullscreen timeout, open behavior, remember history.
- playback: autoplay, resume, rational rate, repeat, late-frame policy, chapter/seek increments.
- video: fit/original/fill, desired zoom/rotation policy, viewport background.
- audio: volume 0..100, mute, preferred language and device ID (not index), optional balance/offset/pitch.
- subtitles: enabled, preferred language, font/size/color/background, offset where supported.
- keys: map stable command ID to validated platform chord.
- limits: typed bounded overrides for permitted caps; never allow unlimited or negative values.
- history: limit, retention, resume enabled and explicit clear.

Resume record: schema version, canonical path/host identity, file size and revision/mtime where reliable,
optional digest if needed, media track identifiers validated at reopen, last actual known PTS as integer
nanoseconds, saved timestamp, effective state. Avoid reading large media entirely just to restore
position. If identity unavailable or contradictory, do not auto-resume. Modified/replaced file not
eligible for resume. Save debounced actual state plus orderly close; never persist drag preview or pending
seek position. Completed playback should not resume at the end; offer restart. History clear affects only
application state, never source media. Use monotonic time for playback; UTC timestamp only for persistence.

CLI (actual syntax to be aligned with siblings): movies [--] FILE...; --help; --version;
--no-resume; --paused; --headless-smoke; --headless-gui FILE; --live-smoke.
Core smoke uses deterministic fake clock/audio/presentation and no window/GPU. GUI smoke uses actual
layout/draw model and optionally actual decode; live smoke opens a real window, plays known local fixture
through real textures and exercises audio where available. Non-interactive checks return PASS, FAIL, SKIP
with distinct exit status; SKIP cannot count as real graphical/audio success. CLI never invokes external
players. Provide useful terminal diagnostics without exposing paths in public reports.

## 7. Repository and working conventions

    movies/
      alire.toml
      movies.gpr
      AGENTS.md
      README.md
      LICENSE
      CHANGELOG.md
      src/
        movies_main.adb
        movies.ads
        ...
      tests/
        alire.toml
        movies_tests.gpr
        src/
        fixtures/MANIFEST.md
      tools/
        alire.toml
        movies_tools.gpr
        src/
      share/
        catalogs/
        icons/
        applications/
      packaging/
        linux/
        windows/
        macos/
      docs/
        SPECIFICATION.md
        IMPLEMENTATION_PLAN.md
        ARCHITECTURE.md
        DEPENDENCIES.md
        PACKAGE_CONTRACTS.md
        FORMAT_SUPPORT.md
        STATE_FORMAT.md
        SECURITY.md
        TESTING.md
        SPARK.md
        BENCHMARKS.md
        TASK_STATUS.md
        RELEASE_REPORT.md
        api.gpr
      .github/workflows/

Root crate binary, tests and tools child crates. Follow actual sibling Alire/GPR layout, pinned GNAT
15.2.1 baseline unless newer approved sibling baseline in M0; -gnat2022, strict warnings, checks/contracts
and -gnatyM120. Project-specific Ada tools: check_all, release_check, release_report, catalogue checks,
fixture generation and packaging through project_tools. Do not copy already-shared helper functionality
or add Python/shell generators. Standard command examples are developer invocations only. Use existing
GNATdoc project exclusions and project config for validation and coverage. Pin approved revisions,
including required transitive dependencies; release build must avoid reliance on development sibling paths.

Use the owner's spec-driven workflow: each task in TASK_STATUS.md has stable ID, milestone, dependency
IDs, goal, entry files, contracts, implementation, automated acceptance IDs, live test evidence when
necessary and status. Follow existing spec schema discovered at M0; no competing task framework.
A task is done only when all acceptance evidence is recorded. Keep a clean build/checkpoint at each
milestone. Cross-repository work is explicitly tracked as dependency blocker/adaptation and not
silently folded into application code.

## 8. Implementation milestones

Each milestone has a gate; tests are implemented in the same milestone as code, not postponed.
All tests should be independent of uncontrolled clock/audio/GPU except the named live lanes.
Suggested source package names may be adjusted after M0; task IDs and acceptance contracts remain.

### M0 — Dependency and API audit

Dependencies: none. Exit: pinned API contract and verified executable probes; audio/V1 blocker list.

- M0.1: inspect current Books, Files, Guikit, Hostkit, Videolib, Audiolib and project_tools manifests,
  docs, public specs and tests. Record exact revisions, build profiles, supported platforms, transitive
  runtime closure, license and existing packaging conventions in DEPENDENCIES.md.
- M0.2: create Ada API probes for opening, inspect, synchronized playback, pause/seek, forward/back step,
  select video/audio/subtitle, device controls, output clock, cancellation, frame lifetime, rendering,
  thumbnail extraction, screenshot encoding and capability extraction. Use actual integrated audio API.
- M0.3: inspect Guikit texture path, layout, font rendering, settings widgets, file dialogs, fullscreen,
  event loop, accessibility, Hostkit path/identity/atomic storage. Define upstream deltas, owners and
  approval requirements. No fictitious APIs. Verify codec and audio-device support matrix; agree any
  practical compatibility prerequisites (including AVC if required) with owner.
- M0.4: define resource and latency budgets, fake seams, fixture rights, cold and live platform lanes.
  Record approved limits and acceptance commands as actual evidence.

Acceptance: M0-A1 compile probes against pinned dependencies; M0-A2 real supported audio+video fixture
produces audio and frames or explicit upstream blocker; M0-A3 capability/format table matches pinned
library; M0-A4 dependency closure and no foreign media decoder; M0-A5 all upstream blockers documented
with owner, expected contract and tests.

### M1 — Project foundation

Depends M0. Entry: root manifest/GPR, tests/tools projects, AGENTS.md.
- M1.1 scaffold executable, library-style headless packages, root alr test targeting real child suite.
- M1.2 add project_tools Ada check program for source, files, test registry, manifest and GNATdoc;
  establish validation configuration, coverage and proof baseline.
- M1.3 CLI version/help, diagnostic codes, catalogue skeleton, reproducible build metadata, initial docs.
Acceptance M1-A1 root/test/tools builds; M1-A2 failing seeded AUnit assertion fails root alr test;
M1-A3 lint catches seeded long line, missing spec docs and absent test registration; M1-A4 help/version
correct; M1-A5 no window/device required.

### M2 — Domain model, commands and fake services

Depends M1. Entry: Movies.State, Commands, Executor, Sessions, Capabilities.
- M2.1 typed IDs, states, snapshots, validated command arguments and availability rules.
- M2.2 dispatch one command registry to CLI, keyboard, menu, widget and accessibility actions.
- M2.3 deterministic fake engine, fake monotonic clock, fake audio device and presentation sink.
- M2.4 controller queue contracts, pending operation semantics and status translation.
Acceptance M2-A1 all legal/illegal state transitions, no operation when unavailable; M2-A2 duplicate UI
routes invoke same executor; M2-A3 unknown duration/position handled; M2-A4 stale generation rejected;
M2-A5 fake audio clock and capability tests work without device/GPU.

### M3 — Real audiovisual engine integration

Depends M2; integrated Videolib/Audiolib prerequisite M0. Entry: Movies.Playback, Controller, Workers.
- M3.1 implement adapter against actual open/inspect/playback API, pass tightened limits and supported
  track policy; map engine errors and metadata.
- M3.2 own session on controller task; cancel, close, consume events and deliver due frames.
- M3.3 connect actual audio output through videolib integration. Expose actual device/track status and clock.
- M3.4 candidate open/rollback, bounded job scheduling, generation gates and resource snapshots.
Acceptance M3-A1 decode raw/MJPEG/VPx/FFV1 regression fixtures as supported; M3-A2 supported audiovisual
fixture emits real audio and video; M3-A3 unsupported track and malformed file classified; M3-A4 opening,
cancellation, failed replacement and close release resources; M3-A5 test headless real-decode adapter.

### M4 — GUI and initial presentation

Depends M3. Entry: GUI.Main_Window, Viewport, Menus, Controls.
- M4.1 reuse sibling lifecycle, theme and event pump; create empty/loading/error view, native frame layout,
  file open, status and media title.
- M4.2 bounded existing Guikit image path with videolib rendering; aspect-correct viewport, colors and clipping.
- M4.3 route input and menu commands through registry; prepare accessibility semantics from first GUI.
Acceptance M4-A1 fake layout/draw tests at several dimensions and DPI; M4-A2 real window shows decoded
nonblank fixture with measured expected pixels or approved readback; M4-A3 resize/minimize/close safe;
M4-A4 open/close via keyboard and pointer; M4-A5 UI responsive during slow open.

### M5 — Synchronized playback and state transitions

Depends M4. Entry: Playback.Controller, GUI.Controls.
- M5.1 play/pause/stop/restart/rate/repeat current, actual time display, buffering/errors and EOS drain.
- M5.2 enforce audiovisual generation on pause/resume, rate and repeat; derive position from engine clock.
- M5.3 handle missing timestamps, decoder backpressure and late-frame policy with truthful UI.
Acceptance M5-A1 fake clock VFR and long simulation (2 hours) no cumulative drift; M5-A2 pause freezes
audio and picture, resume preserves actual position; M5-A3 supported rate changes preserve sync within
M0 agreed tolerance; M5-A4 EOS drains correctly, no audio tail on stop; M5-A5 device stall surfaced
without silent desynchronization.

### M6 — Exact seek, timeline and thumbnails

Depends M5. Entry: GUI.Timeline, Playback.Thumbnails.
- M6.1 implement slider mapping using checked rational arithmetic and engine seek modes; distinguish
  request, landed time and presented frame; disable percentage mapping for unknown duration.
- M6.2 relative seek and paused stepping, latest-only drag lifecycle and cancellation.
- M6.3 independent bounded thumbnail worker, session/track/format keyed cache and actual timestamp label.
Acceptance M6-A1 known frame hashes at seek/step targets including near EOS; M6-A2 reordered/VFR fixtures,
rapid 100 drag requests coalesce and last seek wins; M6-A3 no pre-seek audio/cue/frame after generation;
M6-A4 thumbnail does not disturb active session; M6-A5 unknown/nonseekable behavior and budget overflow.

### M7 — Dynamic textures (Guikit adaptation)

Depends M4, M6. Entry: Guikit generic texture contract and Movies presentation adapter.
- M7.1 use existing dynamic texture API if verified; otherwise obtain approval and implement in Guikit
  independent of application semantics. Add Guikit tests first.
- M7.2 reusable GPU image/staging/fences, immutable per-upload lifetime, explicit release, byte budgets,
  resolution change and fallback/error semantics.
- M7.3 Movies uses new API via presentation layer; suppress redundant upload, instrument bytes/time.
Acceptance M7-A1 pixel correctness at changing sizes and orientations; M7-A2 repeated resize plus upload
and swapchain recreation no stale pixels; M7-A3 memory plateaus over prolonged playback and returns
to baseline after close; M7-A4 icons/text coexist; M7-A5 device loss and quit with in-flight upload safe.

### M8 — Viewing modes

Depends M7. Entry: GUI.Viewport, Fullscreen.
- M8.1 pure geometry for fit/original/fill, bounded zoom, rotation and background; avoid double-orientation.
- M8.2 fullscreen controls/cursor reveal, focus restoration, resize/minimize and display-scale behavior.
Acceptance M8-A1 aspect test anamorphic, portrait, odd sizes, manual quarter turns; M8-A2 fit no clipping,
fill only explicit crop; M8-A3 fullscreen toggles preserve position/selection; M8-A4 hotkeys and focus;
M8-A5 tiny/zero viewport safe.

### M9 — Audio controls and output settings

Depends M5 and M8. Entry: Playback.Audio, GUI.Controls, Settings draft.
- M9.1 capability-aware audio track menu, volume/mute, balance where supported, output device IDs.
- M9.2 select device with transactional outcome; device hotplug/removal recovery or explicit pause/error.
- M9.3 optional offset and pitch preservation wired only if upstream exposes verified semantics.
  Preferred language resolution deterministic; no hidden fallback to silent audio.
Acceptance M9-A1 fake volume/mute and track selection mapping; M9-A2 real audio output and device switch
where hardware allows; M9-A3 failure preserves or explicitly changes state, no old-track audio;
M9-A4 capability-disabled actions; M9-A5 offset/rate metrics across seek/pause and device changes.

### M10 — Subtitles

Depends M6, M8, M9. Entry: Playback.Subtitles, GUI subtitle overlay.
- M10.1 use integrated cue API for selected supported embedded and external local SRT/WebVTT; parse bounded
  text upstream; no automatic external subtitle file loads without explicit policy.
- M10.2 stable cue selection and generation; font, size, background/color, wrapping and safe area,
  language fallback and offset if supported.
Acceptance M10-A1 exact cue set around boundary, overlaps, seek/step/loop/rate; M10-A2 multilingual,
RTL/mixed direction, long cues and unsupported styling; M10-A3 no network or active content;
M10-A4 subtitles readable fullscreen, accessibility semantics; M10-A5 switching external/embedded clears old cues.

### M11 — Queue, navigation and track policies

Depends M6, M9, M10. Entry: Playback.Queue, GUI.Queue.
- M11.1 stable occurrence IDs, bounded ordered queue, repeat current/queue, previous/next, EOS-driven
  next, cancellation and explicit errors for bad files. Skip bad items only under user-visible configured
  policy, not an infinite repeat.
- M11.2 chapter list, metadata-driven chapter seek, supported/default video/audio/subtitle choices,
  switching without stale presentation; language preference selection.
Acceptance M11-A1 duplicates/reorder/remove active entry safely, no deletion of files; M11-A2 supported
EOS transition preserves queue ordering; M11-A3 malformed/missing next item and repeat failure bounded;
M11-A4 chapter unknown/unsorted handled safely; M11-A5 track switch generation and selected metadata correct.

### M12 — Metadata and screenshots

Depends M7, M10, M11. Entry: GUI.Media_Info, Screenshots, Diagnostics.
- M12.1 media inspector from authoritative metadata/capabilities, diagnostic list and selected tracks;
  report exact known/unknown fields and engine accounting.
- M12.2 bounded screenshot job of displayed frame, PNG encoding using Imagelib, save picker and explicit
  overwrite confirmation. Do not include GUI controls; preserve crop/orientation/aspect; subtitle inclusion
  only if implemented and tested. Write temporary output then commit safely.
Acceptance M12-A1 container/codec distinction and unknown values; M12-A2 screenshot decoded pixel
comparison against presented frame, dimensions, optional subtitle mode; M12-A3 no source overwrite
even by alias/symlink; M12-A4 canceled/disk full/write error leaves no falsely successful export;
M12-A5 screenshot during seek captures displayed generation only.

### M13 — Settings and persistence

Depends M9–M12. Entry: Settings, History, Resume, Keybindings.
- M13.1 TOML schema, defaults, validation, version migration and settings panel via sibling widgets.
- M13.2 versioned bounded JSON recent/resume state, identity/revision check, debounced atomic writes,
  privacy control and concurrent instances.
- M13.3 keybinding validation, conflict reporting and command routing. Restore valid geometry and output
  preference, not unavailable device or invalid source.
Acceptance M13-A1 restart resumes correct actual PTS and track/preferences; M13-A2 replaced/changed source
does not resume, missing path recoverable; M13-A3 corrupt/truncated/future schema safe; M13-A4 interrupted
write and concurrent writers preserve valid state; M13-A5 history disable/clear works, source unchanged;
M13-A6 keyboard remap and collision handling.

### M14 — Desktop integration

Depends M13. Entry: Platform, CLI, share and packaging.
- M14.1 file picker/drop/CLI and desktop associations using established Guikit/Hostkit patterns; Unicode
  and special paths passed as arguments, not shell interpolation. Local regular file validation.
- M14.2 icons, localized launcher metadata, MIME association list limited to actually supported types;
  no stealing default associations. Integrate with Files through normal platform open-with behavior.
Acceptance M14-A1 CLI -- and Unicode paths, multiple items, missing path and drop behavior;
M14-A2 start via desktop launcher and open-with; M14-A3 same file opens without import or mutation;
M14-A4 blocked network URL, special file and unsupported extension/content.

### M15 — Accessibility and localization

Depends M14. Entry: GUI.Accessibility, Localization, catalogue tools.
- M15.1 all messages/catalogue keys, plural/time formatting, fallback, Unicode text and RTL layouts.
- M15.2 role/name/state/slider semantics, keyboard focus, screen-reader actions through same registry,
  accessible track lists and status changes throttled.
- M15.3 live assistive technology validation on claimed platforms through actual existing A11y backend.
Acceptance M15-A1 complete catalogues and placeholders; M15-A2 German/Danish/English and RTL layout
probes; M15-A3 keyboard-only playback, seek, track, settings, fullscreen and close; M15-A4 semantic tree
and actions; M15-A5 actual screen reader results documented, no unsupported platform falsely claimed.

### M16 — Security and robustness

Depends M15. Entry: tests, SECURITY.md, resource/cancellation tooling.
- M16.1 generated Ada adversarial fixture corpus (truncation, invalid metadata, hostile geometry,
  oversized cues, huge duration, invalid config, unsupported codec, malicious embedded links).
- M16.2 open/seek/close/device/renderer race and resource limits; no unbounded queues, leaked handles/tasks
  or old-generation content. State persistence and export path security.
- M16.3 fault injection at every boundary, allocator/budget and backend failure, permission errors;
  verify read-only source hashes and no spontaneous network or subprocess.
Acceptance M16-A1 no crashes/hangs/unbounded growth on corpus under test budget; M16-A2 1,000 repeated
open/seek/close cycles no internal retained handles at quiescence; M16-A3 close during all pending
operations; M16-A4 exact status classification and no false success; M16-A5 source SHA-256 unchanged.

### M17 — Performance and resource management

Depends M16. Entry: BENCHMARKS.md, Ada benchmark tool, instrumentation.
- M17.1 benchmark on Ryzen 7 7840U / 32 GiB reference platform and release profile; pin test fixture hashes,
  resolution/codec/audio, OS, compiler, refresh rate, power settings and test duration.
- M17.2 measure open/seek latency, decode vs RGBA conversion vs GPU upload/present, frame drop, A/V offset,
  audio underrun, CPU/GPU peaks, idle, queue pressure and shutdown. Test 30-minute real playback plus
  2-hour fake-clock simulation at 24/30/60fps and VFR as supported.
- M17.3 optimize only demonstrated bottlenecks: dynamic texture reuse, coalescing, bounded ahead frames,
  approved upstream improvements. No weakening correctness, checks, quality or resource bounds.
Acceptance M17-A1 measured baseline and repeatable command; M17-A2 predefined limits from M0 honored;
M17-A3 no clock drift/audio desynchronization beyond agreed tolerance; M17-A4 GUI responsive on slow
decode, no hot idle spin; M17-A5 performance claims match evidence, regressions explained/fixed.

### M18 — Cross-platform packaging

Depends M15–M17. Entry: project_tools packaging tools and platform manifests.
- M18.1 reuse current shared staging/packaging policy; ship license, assets, fonts, locale data,
  platform-approved dependencies and actual version. Ada tools produce reproducible generated artifacts.
- M18.2 Linux launcher/MIME, deb/rpm as supported; Windows installer/associations; macOS bundle/dmg;
  existing native toolchain/packagers permitted. No sibling development references at runtime.
- M18.3 CI matrix builds root/test/tools, executes headless tests and separate actual graphical/audio
  smoke lane on each claimed platform. Unsupported/unavailable platform is explicitly not release-ready.
Acceptance M18-A1 clean install/start/open/uninstall; M18-A2 actual video display plus audible audio on
claimed platform; M18-A3 accurate version/metadata, catalogues/assets resolve; M18-A4 no unapproved
dependencies; M18-A5 installation does not remove source media or user state without explicit choice.

### M19 — Release verification

Depends all. Entry: release_check, release_report, TASK_STATUS.md, quality integration.
- M19.1 generate GNATdoc, format matrix, security/support/architecture/settings docs, benchmark and test
  evidence; check completeness and provenance. Register actual ada_quality/quality_manager/improve
  integration using current schemas and commands; no invented format.
- M19.2 full clean validation and release builds; AUnit, coverage, GNATprove applicable scopes, GUI and
  audio live smoke, packaging, security and dependency review.
- M19.3 machine-readable reports for each gate (ID, status, command, platform, artifact hash, reason).
  Test release checker with seeded low coverage, missing catalogue, stale generated file, failing test,
  skipped mandatory platform lane and absent fixture; remove seeds before release.
Acceptance M19-A1 every mandatory milestone acceptance evidence present; M19-A2 >=90% measured line
coverage in project-owned measured sources (scope/exclusions explained, no exclusion merely to hit target);
M19-A3 applicable proof obligations pass and justified scope documented; M19-A4 actual audible A/V playback
and live graphics validation; M19-A5 all required checks PASS, not SKIP; M19-A6 complete release artifacts
and documented limitations. Owner approves any explicit scope reduction before release.

## 9. Milestone sequencing and cross-repository changes

Critical path: M0 -> M1 -> M2 -> M3 -> M4 -> M5 -> M6 -> M7 -> M8 -> M9 -> M10 -> M11
-> M12 -> M13 -> M14 -> M15 -> M16 -> M17 -> M18 -> M19.
M7 extension can be designed after M4 and implemented upstream in parallel; M9 audio-control development
may start once M5 passes; settings schema and localization begin earlier so that subsequent work uses
stable keys. Do not merge out-of-order work that breaks prerequisites. M0 should explicitly identify and
resolve upstream blockers or reserve them as dependency tasks before the corresponding milestone.
Audible playback is part of M3/M5, not a feature postponed until M9; M9 completes controls/preferences.
Audiolib and its integration are assumed available, not projects to implement in this plan.

## 10. Verification matrix

| Concern | Automated gate | Live / evidence |
|---|---|---|
| Media capability truth | Compare application matrix to actual upstream capabilities; positive and negative binding fixtures | Representative supported real media |
| Audio and timing | Fake audio-device and engine clock, event/generation/rate tests | Audible, synchronized playback; measured offset and underruns |
| Video and geometry | Golden decoded/RGBA frames, aspect/crop/rotation, dynamic texture budget | Readback/nonblank smoke, actual window/resize/fullscreen |
| Cancellation | Queue saturation, latest seek, stale result, cancel/open/close races | Real slow decode and renderer teardown |
| Persistence | Corrupt schemas, atomic/locking, file revision, bounded parser and Unicode | Restart from installed launcher |
| Subtitles/accessibility | Cue sets, text wrapping/RTL, semantic widget tree and actions | Live screen reader and readable fullscreen captions |
| Security | Hostile inputs, bounded arithmetic, immutable source hashes, no ambient network | Documented adversarial stress and dependency closure |
| Packaging | Manifest/assets/version/installer checks | Clean install/open/uninstall per claimed OS |
| Quality | Strict builds, AUnit, GNATdoc, coverage >=90%, applicable GNATprove | Owner quality suite and release report |

Use independent known-answer fixtures and upstream fixture hashes with redistribution rights verified.
Never treat format reporting alone as evidence of actual playback. Fixtures generated by project-owned
tools use Ada; do not introduce third-party encoders/decoders into the default build/test path.
Real device/graphical tests complement, not replace, deterministic fake tests. Where actual test
hardware cannot exercise a feature, mark SKIP with reason and do not claim it as verified.
Recommended initial performance acceptance (confirm in M0): seek UI immediate pending feedback within
100 ms under workload, controller queue bounded, normal 1080p24/30 supported representative fixture
plays in real time on reference hardware if upstream decoder permits, measured steady A/V sync within
agreed fixture-specific tolerance (propose <=80 ms at normal rate, excluding explicitly signaled
buffering/discontinuities). Define actual measurement method using known audio/video timestamps and
device/presentation evidence; do not substitute UI slider time for synchronization. Slower codecs or
larger resolutions may be explicitly unsupported on reference hardware; no false all-codec guarantee.

## 11. Developer commands and quality workflow

Actual commands must be validated in M1 and names aligned with sibling conventions. Proposed:
    alr build --validation
    alr test
    alr --chdir=tests build
    tests/bin/movies_tests
    alr --chdir=tools build
    tools/bin/check_all
    tools/bin/release_check
    tools/bin/release_report --check
    bin/movies --headless-smoke
    bin/movies --headless-gui tests/fixtures/known_av_fixture
    bin/movies --live-smoke

Use project_tools low-level helpers for checks, not a separate scripting layer. Integrate measured
coverage, proof, GNATdoc, source hygiene, test completeness, dependency and reproducibility evidence
into the standard owner quality workflow. Continuous quality findings become spec-workflow tasks
through existing improve tooling; use current schemas and explicit evidence. Avoid auto-modifying
other repositories without owner approval. CI verifies actual test execution, not just command exit
success from an empty suite.

## 12. Definition of done

V1 complete when a user can install Movies on a validated platform, open a supported audiovisual file
from its existing path, hear synchronized audio and see correct video, control playback and seek,
step frames, choose tracks/devices, display subtitles, use fullscreen, queue local files, inspect
metadata, capture screenshots, close/reopen and resume accurately, and operate the application via
keyboard and supported accessibility services without changing the media file. All gates M0–M19
must pass, resource limits and upstream restrictions documented, and no release claim based solely
on metadata inspection, fake audio, or skipped platform verification.

## 13. Reference repositories and planning decisions

- https://github.com/bracke/videolib (README, docs/FORMAT_SUPPORT.md, playback/rendering/thumbnail specs
  reviewed prior to the owner's explicit assumption of audio integration)
- https://github.com/bracke/guikit (README and Vulkan public spec; static image/dynamic texture boundary)
- https://github.com/bracke/books and https://github.com/bracke/files (application and Alire/GPR conventions)
- https://github.com/bracke/hostkit and https://github.com/bracke/project_tools (system and tooling boundaries)

Proposed defaults include license matching sibling GUI apps, Linux-first validation with three-platform
target, one active session, temporary queue, JSON history/TOML settings, resource caps, shortcut set,
screenshot semantics and optional controls gated by actual upstream features. These are design proposals,
not evidence of an implemented application. The owner explicitly decided to assume working Audiolib
integration in Videolib, so audio is mandatory in V1. Current exact post-integration codec/device APIs,
the dynamic texture API and all platform validation are M0 verification tasks.
