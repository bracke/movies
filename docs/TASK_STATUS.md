# Milestone status

## Current status for 0.1.0-dev

**Release blocked.** [The release report](RELEASE_REPORT.md) records the verified results for
`0078d45`. [The implementation plan](../movies_implementation_plan.md) defines 101 criteria.
The [milestone review](MILESTONE_ACCEPTANCE.md) separates 91 historical results from ten open
criteria. All require current build review. See the [installation](INSTALL_ACCEPTANCE.md) and
[playback](PLAYBACK_ACCEPTANCE.md) records for the remaining measurements.

[Portable CI](https://github.com/bracke/movies/actions/runs/52589863835) passed on all four targets.
The [manual verification run](https://github.com/bracke/movies/actions/runs/52589880779) includes
the sustained probes. The local release checker accepted coverage, proof, AUnit, API and fixture
evidence. Playback, installation and milestone approvals remain open.

## Textrender update

The development build pins Textrender `c9b7cc1` and enables enhanced grayscale rendering with
automatic hinting. The Guikit integration patch incorporates pixel snapping and rendering options
from `128bb82`. Historical release results predate this change. Publication remains blocked
pending current acceptance evidence.

## Interface languages

Movies uses the 16 full interface languages in Files. Locale files containing only weekday names
or formatting data do not add interface choices. Audio and subtitle preferences use the same list.
The first four stored values retain their original meaning. Five languages mirror controls, pointer
coordinates and accessible bounds. The catalogue checker requires every key in all 16 languages.
The Linux desktop actions and AppStream descriptions have the same translations.

All 20 AUnit groups passed. The local live coverage run measured 90.26% (5,732 of 6,350 lines).
The deliberate missing-display probe reported SKIP. With a virtual display, the palette opened
and its mirrored close button responded to clicks in all five right-to-left languages.
Headless GUI checks and help output passed in all 16 languages. Native-speaker review remains open.

## Command palette

Movies now uses the Files command palette component with the same window proportions, title,
search field, two-line results, shortcut labels, scroll indicator and close button. All 49 commands
have searchable descriptions in all 16 languages. Right-click menus retain compact rows.

The pinned Linux build passed 20 AUnit groups and the live coverage gate at 90.32% (5,674 of
6,282 application lines). The short window probe submitted 75 frames and paired 74 timestamps
with 19.375 ms peak offset. One earlier transition run exceeded the 80 ms limit at 82.97 ms.
The final run peaked at 44.56 ms. The no-display negative probe returned the expected skip.
These checks do not replace the build-specific release review above.

## Movie tab verification

Open queues grow dynamically. Ctrl+Shift+T restores up to 25 closed tabs at their former positions.
The destination previews insertions and overlapping windows resolve by most recent focus.
Opt-in sessions restore all registered windows paused. Each saved window is limited to 4,096
open queues and 4 MiB. An isolated KWin restart restored two windows with different tab counts.
Closing the second window's extra tab saved one open and one recently closed queue.
The strip handles reordering, dragging out to a new or existing window, middle-click close, scroll arrows,
wheel navigation, path tooltips and targeted drops. The picker, queue and recent list can
open a selection in a new tab. Tab commands appear in the palette and shortcut settings.
The [session format](STATE_FORMAT.md#movie-tab-sessions) describes opt-in restoration.

The validation build and both headless probes passed with pinned dependencies. In that workspace,
all 20 AUnit groups, both fixture inventories, GNATdoc, the release checker self-test
and the timeline proof passed. Linux live coverage reached 90.13% (5,534 of 6,140 lines).
The virtual desktop run passed audio, Vulkan, multitrack and transition checks. It recorded
38 ms peak transition offset and 74 paired timestamps in 75 frames with 7.25 ms peak offset.
The negative probe without a display returned the expected skip. The required live probes passed.
The transfer tests also cover stale window registrations, overlapping peers, cancellation on
timeout and rejection of a competing move. A late save after clearing history was discarded.

On an isolated Linux desktop, detaching created a new Movies process and moving a tab between
two existing KWin windows produced a matching acknowledgement. A restart restored two tabs.
Closing one and exiting saved one open and one recently closed tab. Automated tests exercised
external subtitle transfer, rejection of malformed input, missing sources and history opt-out.

The sibling development checkout of Zlib failed to compile during a separate local build.
These results do not complete the sustained, installation or human playback acceptance checks.

## Public API documentation

All 13 application specifications and the Evidence_Inputs tool specification have summaries and
rendered package descriptions. GNATdoc reported zero missing documentation warnings. The 23 generated
pages had descriptions and no unprocessed tags. The source and API checks rejected a missing summary,
an undocumented enumeration literal and an omitted specification in disposable copies.

The isolated [documentation checks](TESTING.md#public-api-documentation), 19 AUnit groups, both
fixture inventories, release checker self-test and timeline proof passed. The source edits changed the
input digest. The earlier live coverage measurement remains specific to the snapshot below.

## Earlier verification of 73bba5c

With the pinned CI dependencies, the 480 × 320 live probe viewport passed Linux Vulkan smoke,
multitrack playback, transitions and the 75-frame window test. The latter paired 74 timestamps
with 18.25 ms peak offset. The isolated release checker accepted 4,277 of 4,744 application lines
(90.15%), all 19 AUnit groups, the timeline proof, API and fixtures. Both fixture inventories passed.
The smaller viewport affects automated probes only. Earlier runs at the default window size missed
frames under heavy CPU load. Sustained playback, native install reviews and milestone sign-off remain open.

The live coverage suite now measures transitions and checks the 4,096-character input bound.
Linux negative tests remove the display variables in child processes and require status 77 from the
live probe and status 1 from an ordinary launch. The required live tests still need a working display.
The virtual sound server uses a 200 ms buffer for timing probes only. The standalone short playback
probe reported 75 frames, zero missed publications, 74 paired samples and a 14.875 ms peak offset.
A local coverage run measured 90.13% but changed dependency sources invalidated its evidence.

Native build and desktop checks now cover pull requests targeting main. Main pushes request installation
checks on all four runners after successful builds. Windows failures retain available binaries and logs
for three days. A separate cache shares raw i18n downloads across platforms. Local checks verified
cache key normalization and invalidation, workflow syntax and the offline desktop and AppStream validators.
The AppImage, DEB, RPM and tar.gz each contained the exact validated AppStream file and passed SHA-256 checks.
The AppImage passed both smoke tests. All 19 AUnit groups, both fixture inventories, GNATdoc and the
timeline proof passed. Hosted installation and sustained playback evidence remain pending.

CI now targets Linux x86-64, Windows x86-64 and both Mac architectures on GitHub-hosted runners.
Development packages carry a commit timestamp and SHA. Tag publication requires ten verified packages,
the reviewed release gate and successful desktop, sustained playback and installer checks.
Local Linux checks passed for four package digests, both AppImage smoke modes, virtual audio,
single-track and multitrack Vulkan playback and transitions with a 200 ms virtual PulseAudio buffer.
The transition probe retains the 80 ms limit and detects three seconds without sample progress.
Release validation with synthetic files rejected incorrect tags and missing, modified or extra packages.
[Portable checks](https://github.com/bracke/movies/actions/runs/52575203152) passed on all four
platforms. The [native workflow](https://github.com/bracke/movies/actions/workflows/verify.yml)
uses only GitHub-hosted runners and generates synthetic fixtures from Ada. It tests installations
after successful builds on main, tags and manual runs. The sustained job runs on manual dispatch
and version tags. Publication requires a matching version tag and all release gates.

## Earlier implementation and verification notes

The following entries describe earlier builds. The current report above supersedes their status
and coverage figures. Earlier Linux checks verified extracted DEB and tar.gz launchers and RPM
archive integrity. Mounted FUSE execution still needs verification.

The code review addressed CR-01 through CR-11. The controller distinguishes bookmarks from explicit navigation, retains external scripts while hidden, clears presentation work on idle transitions and applies relative commands in order. Settings saves acknowledge failures independently of playback updates. Stop and Close discard pending batches. KDE history messages use acknowledged delivery and bounded retries. The Windows icon uses the shared artwork.

CR-02 and CR-03 now use Hostkit.Fs.Move_Exclusive. F4 or Replace confirms the existing PNG revision. Movies verifies the entry after moving it aside, publishes exclusively and attempts an exclusive restore on failure. The path can briefly be absent. See [recovery](SECURITY.md) for a late collision.

Linux verification for the Hostkit extension passed 191 Hostkit tests. Five platform-specific tests were skipped (four Windows, one macOS). With the modified Hostkit and a stable local dependency snapshot, all 19 Movies groups passed. The replacement probes preserved a competing file and the original on a late collision, restored the original on an injected publication error, and cleaned up after injected ENOSPC and EIO writes. The release build, headless checks, source checks, API documentation and timeline proof passed on that snapshot. After the concurrent XZ edits, the working checkout also passed the application, test, tool and full benchmark builds, 19 AUnit groups, source checks, both headless checks and all four Linux export probes.

The release checker now binds measurements to source and dependency digests. Earlier review records and coverage are historical. The native runners and a new review must provide current evidence before release.

Review verification on 2026-12-29 passed all 19 AUnit groups on the working checkout and the clean dependency snapshot. The release build, headless smoke, headless GUI, source checks, API documentation and timeline proof passed. The snapshot also passed four clock simulations and 1,000 lifecycle cycles with four descriptors and one thread at the end. In a disposable copy, changing a source or dependency lock invalidated all three recorded outputs. Changing only the AUnit log invalidated only the AUnit result. LLVM compiled the ten-size Windows icon resource. Native Windows installer behavior and platform checks were pending at that point.

The Movies homepage action passes a fixed GitHub URL to the default browser through Hostkit. It stays available alongside New Window when recent history changes.

The Files comparison added a New Window taskbar action with the Movies film reel icon, independent Basic and High Contrast icon styles, recording and clear-on-save switches, and a 500-entry resume store with a separate visible list. The accessibility tree exposes checkboxes, stepper actions, input text and caret, panel context, the playback status and screenshot confirmation actions. Finder document events use Guikit's GLFW handler and the Mac bundle uses an ICNS generated from the film reel. Native macOS and Windows validation remains open.

The history owner publishes successfully opened movies and their containing folders through KDE Activity Manager or Hostkit app tasks. A folder argument enters the file picker. Clearing and disabling history remove the desktop entries. Automated checks cover opt-in, scoped KDE messages, launcher escaping, shared parent folders and saved resume state.

The launcher and running window share a scalable film reel. Movies loads the icon relative to the executable and sets it before showing the window. The desktop entry matches the Movies window class.

The Files interface is the reference for M4. The owner clarified that the commands grouped in section 5 belong in a toolbar, right-click menus and a searchable palette. There is no menu bar. The Linux window check exercised the picture and sound menus, outside dismissal, the settings button and Ctrl+P search. The headless check also covers the 240×180 layout and selection of a queue occurrence.

The follow-up added multi-file selection, delayed shortcut hints, settings steppers and switches, and Save, Reset and Cancel actions. The inspector exposes track and chapter actions and row copying. Modifier bindings, locale, scale, playback defaults, frame and subtitle limits, balance, pitch preservation, audio delay and late-frame behavior persist in schema 1. The Linux window check opened settings at 150% with Danish labels and opened the focused inspector row menu. The engine test covered 0.25× through 4× and both signs of audio delay. The new Windows and macOS output implementations have compiler checks only.

In an isolated desktop the package opened three files together and appended all three again. The six queue entries retained their order. A right-click on the second audio row switched the paused player from Danish to English. F3 saved Ctrl+Alt+P for Open and the new binding opened the picker. Five consecutive AUnit runs passed the subtitle swap and UTF-8 truncation tests. The earlier intermittent timeout has not been conclusively traced.

The source bundle uses the recorded clean Zlib revision. After the separate Zlib changes landed, a local release build with Zlib 565952af5cbe6e99e5eb7e6b7be800aa25df0cb0 passed the headless GUI and fixture checks too. The full Ada Quality assessment predates these changes. Complexity findings remain open.

## Milestone work and remaining checks

| Milestone | Implemented and exercised | Remaining acceptance work |
|---|---|---|
| M0 | Local API, license and base revision inventory | Freeze changed revisions and review distribution notices |
| M1 | Three Alire roots, strict builds, GNATdoc and AUnit | Reproduce on clean target hosts |
| M2 | Typed commands, bounded channel, stamps, manual clock | Exhaustive state and fault injection |
| M3 | Videolib player, live PCM output, 127 binding rows | Per-profile end-to-end fixture matrix |
| M4 | Vulkan, picker, drop, resize-aware submissions, Files-style toolbar, contextual right-click menus and searchable command palette | Real high-DPI and multiple monitor testing |
| M5 | Acknowledged pause, resume, seek, frame publication and two-hour manual clock tests | Physical device loss and sustained drift |
| M6 | Timeline, prepared navigation, preview cancellation, bounded track-aware thumbnail cache | VFR boundaries, slow seek and rapid-drag stress |
| M7 | Separate dynamic texture, bulk copy, staging and live readback | Sustained allocation plateau and native runners |
| M8 | Integer viewport geometry, fit, cropped fill, original, zoom, background, rotation and timed fullscreen overlays with Linux readback | Multi-monitor and non-Linux fullscreen transitions |
| M9 | Gain, mute, balance, 0.25×–4× rate, pitch control, manual sync, track cycling and Linux sink enumeration, persisted IDs, USB and HDMI switching and sampled A/V offset | Physical hotplug, non-Linux selection and sustained timing |
| M10 | Embedded text selection, external SRT/WebVTT, style, timing and truncation warning | Additional script and font combinations on native desktops |
| M11 | Queue operations, repeats, stable occurrence IDs, editing inactive entries, ordered chapter navigation, language selection and default fallback | Extended multi-track stress and failure recovery |
| M12 | Inspector with localized labels, profile data, speaker positions, queue depth, engine accounting, track, color and scan details. Single PNG worker with optional captions, revision-checked replacement confirmation and decoded pixel checks | Crop matrix and fault injection |
| M13 | Ctrl+, settings, F3 shortcut editing and conflict reporting, languages, volume, mute, recent-file picker, window size, validated track IDs, autoplay, repeat defaults, periodic opt-in history with age and count limits and private writes | Monitor changes, migration and crash recovery |
| M14 | CLI, background directory scans, file drops, localized Linux launcher and scalable icon | Installed association tests and native Finder event verification |
| M15 | Three catalogs, keyboard focus, accessible transport, playback slider, commands, file picker, settings, queue and Linux Orca focus | Speech and braille, platform-specific validation, screen reader review of localized labels and text expansion |
| M16 | Verified descriptor reads, revision checks, limits, cancellation, 1,000 open/seek/stop cycles and negative tests | Cross-open replacement, failure injection, extended hostile inputs |
| M17 | Parallel direct rendering, byte comparisons, continuous playback CSV and simulated 24/30/60 fps and VFR, generated 30-minute CI input | Sustained playback results, soak, drift and resource limits |
| M18 | AppImage, DEB, RPM, Windows setup, macOS DMG, archives, checksums and disposable installation jobs | Review native DLL and framework payloads, installer lifecycle and CI hosts |
| M19 | Measured coverage, proof, documentation, per-criterion release checks, fixture digests, quality registration | Quality findings, platform evidence, release artifacts and final review |

## Files keyboard conventions

Shared defaults follow the command registry in Files. F7 cycles the theme, Ctrl+, toggles settings, Ctrl+4 toggles information, Ctrl+P opens the palette and F11 toggles fullscreen. Ctrl+W closes the current tab. In settings Ctrl+S saves, Space advances choices and Ctrl+Tab or Ctrl+Shift+Tab switches sections. In the file picker Ctrl+L focuses path entry, Ctrl+R or F5 refreshes, Alt+Up opens the parent, Ctrl+I inverts the selection and Ctrl+Shift+A deselects all. Movie-specific playback actions keep their existing bindings. The settings loader migrates old defaults while preserving custom assignments.

## Task index

Each ID links to the requirement and contract in the plan. Paths are relative to the repository root. Each task remains open until its milestone gates pass. The table above describes current implementation and missing work. The acceptance ranges identify the applicable milestone checks. See MILESTONE_ACCEPTANCE.md for individual results, TESTING.md for commands and RELEASE_REPORT.md for live results.

| Task | Depends on | Entry point or evidence | Gates |
|---|---|---|---|
| [M0.1](../movies_implementation_plan.md#L413) | — | Dependency review · `docs/DEPENDENCIES.md` | M0-A1–A5 |
| [M0.2](../movies_implementation_plan.md#L416) | — | Player API exercises · `tests/src/movies_tests.adb` | M0-A1–A5 |
| [M0.3](../movies_implementation_plan.md#L419) | — | Guikit integration · `src/movies-gui-session.adb` | M0-A1–A5 |
| [M0.4](../movies_implementation_plan.md#L423) | — | Budgets and fixtures · `docs/SECURITY.md` | M0-A1–A5 |
| [M1.1](../movies_implementation_plan.md#L434) | M0 | Alire test action · `alire.toml` | M1-A1–A5 |
| [M1.2](../movies_implementation_plan.md#L435) | M0 | Source and suite checks · `tools/src/check_all.adb` | M1-A1–A5 |
| [M1.3](../movies_implementation_plan.md#L437) | M0 | CLI and diagnostics · `src/movies_main.adb` | M1-A1–A5 |
| [M2.1](../movies_implementation_plan.md#L445) | M1 | Snapshot and validation · `src/movies-commands.ads` | M2-A1–A5 |
| [M2.2](../movies_implementation_plan.md#L446) | M1 | Command routing · `src/movies-gui-session-dispatch.adb` | M2-A1–A5 |
| [M2.3](../movies_implementation_plan.md#L447) | M1 | Simulated device · `src/movies-commands.adb` | M2-A1–A5 |
| [M2.4](../movies_implementation_plan.md#L448) | M1 | Mailbox and acknowledgements · `src/movies-playback.adb` | M2-A1–A5 |
| [M3.1](../movies_implementation_plan.md#L456) | M0, M2 | Inspection and decoding · `src/movies-media.adb` | M3-A1–A5 |
| [M3.2](../movies_implementation_plan.md#L458) | M0, M2 | Controller task · `src/movies-playback-controller.adb` | M3-A1–A5 |
| [M3.3](../movies_implementation_plan.md#L459) | M0, M2 | Output and device clock · `../videolib/src/videolib-players.adb` | M3-A1–A5 |
| [M3.4](../movies_implementation_plan.md#L460) | M0, M2 | Candidate promotion · `src/movies-playback.adb` | M3-A1–A5 |
| [M4.1](../movies_implementation_plan.md#L468) | M3 | Lifecycle and loading · `src/movies-gui-session.adb` | M4-A1–A5 |
| [M4.2](../movies_implementation_plan.md#L470) | M3 | Image layout · `src/movies-gui-draw.adb` | M4-A1–A5 |
| [M4.3](../movies_implementation_plan.md#L471) | M3 | Command semantics · `src/movies-gui-nodes.adb` | M4-A1–A5 |
| [M5.1](../movies_implementation_plan.md#L479) | M4 | Transport and EOS · `src/movies-playback.adb` | M5-A1–A5 |
| [M5.2](../movies_implementation_plan.md#L480) | M4 | Clock and queue control · `../videolib/src/videolib-players.adb` | M5-A1–A5 |
| [M5.3](../movies_implementation_plan.md#L481) | M4 | Display timestamps · `src/movies-gui-draw.adb` | M5-A1–A5 |
| [M6.1](../movies_implementation_plan.md#L490) | M5 | Checked positions · `src/movies-timeline.adb` | M6-A1–A5 |
| [M6.2](../movies_implementation_plan.md#L492) | M5 | Drag and step · `src/movies-gui-session-dispatch.adb` | M6-A1–A5 |
| [M6.3](../movies_implementation_plan.md#L493) | M5 | Thumbnail worker · `src/movies-previews.adb` | M6-A1–A5 |
| [M7.1](../movies_implementation_plan.md#L501) | M4, M6 | Dynamic texture contract · `../guikit/src/guikit-vulkan.ads` | M7-A1–A5 |
| [M7.2](../movies_implementation_plan.md#L503) | M4, M6 | Staging and lifetime · `../guikit/src/guikit-vulkan-atlas_uploads.adb` | M7-A1–A5 |
| [M7.3](../movies_implementation_plan.md#L505) | M4, M6 | Upload and presentation · `src/movies-gui-session.adb` | M7-A1–A5 |
| [M8.1](../movies_implementation_plan.md#L513) | M7 | Fit and crop · `src/movies-viewport.adb` | M8-A1–A5 |
| [M8.2](../movies_implementation_plan.md#L514) | M7 | Fullscreen and focus · `src/movies-gui-session.adb` | M8-A1–A5 |
| [M9.1](../movies_implementation_plan.md#L522) | M5, M8 | Track and output controls · `src/movies-playback.adb` | M9-A1–A5 |
| [M9.2](../movies_implementation_plan.md#L523) | M5, M8 | Output validation · `../videolib/src/videolib-players.adb` | M9-A1–A5 |
| [M9.3](../movies_implementation_plan.md#L524) | M5, M8 | Optional features remain gated · `docs/DEPENDENCIES.md` | M9-A1–A5 |
| [M10.1](../movies_implementation_plan.md#L533) | M6, M8, M9 | Embedded and local text · `src/movies-playback.adb` | M10-A1–A5 |
| [M10.2](../movies_implementation_plan.md#L535) | M6, M8, M9 | Cue styling · `../videolib/src/videolib-subtitles-drawing.adb` | M10-A1–A5 |
| [M11.1](../movies_implementation_plan.md#L544) | M6, M9, M10 | Queue and repeat · `src/movies-playback.adb` | M11-A1–A5 |
| [M11.2](../movies_implementation_plan.md#L547) | M6, M9, M10 | Chapter and track selection · `src/movies-gui-inspect.adb` | M11-A1–A5 |
| [M12.1](../movies_implementation_plan.md#L556) | M7, M10, M11 | Metadata and diagnostics · `src/movies-media.adb` | M12-A1–A5 |
| [M12.2](../movies_implementation_plan.md#L558) | M7, M10, M11 | Frame capture and PNG publication · `src/movies-media.adb` | M12-A1–A5 |
| [M13.1](../movies_implementation_plan.md#L569) | M9–M12 | Settings validation · `src/movies-settings.adb` | M13-A1–A6 |
| [M13.2](../movies_implementation_plan.md#L570) | M9–M12 | Resume and privacy · `src/movies-history.adb` | M13-A1–A6 |
| [M13.3](../movies_implementation_plan.md#L572) | M9–M12 | Key bindings and window size · `src/movies-gui-session.adb` | M13-A1–A6 |
| [M14.1](../movies_implementation_plan.md#L582) | M13 | File input · `src/movies-chooser.adb` | M14-A1–A4 |
| [M14.2](../movies_implementation_plan.md#L584) | M13 | Launcher and MIME types · `share/applications/movies.desktop` | M14-A1–A4 |
| [M15.1](../movies_implementation_plan.md#L593) | M14 | Translations · `share/catalogs/movies.catalog` | M15-A1–A5 |
| [M15.2](../movies_implementation_plan.md#L594) | M14 | Accessible controls · `src/movies-gui-nodes.adb` | M15-A1–A5 |
| [M15.3](../movies_implementation_plan.md#L596) | M14 | Linux Orca focus and AT-SPI actions · `docs/TESTING.md` | M15-A1–A5 |
| [M16.1](../movies_implementation_plan.md#L604) | M15 | Malformed inputs · `tests/src/movies_tests.adb` | M16-A1–A5 |
| [M16.2](../movies_implementation_plan.md#L606) | M15 | Quiescent resources · `tools/bench/lifecycle_probe.adb` | M16-A1–A5 |
| [M16.3](../movies_implementation_plan.md#L608) | M15 | Fault tests · `tests/src/movies_tests.adb` | M16-A1–A5 |
| [M17.1](../movies_implementation_plan.md#L617) | M16 | Reference system · `docs/BENCHMARKS.md` | M17-A1–A5 |
| [M17.2](../movies_implementation_plan.md#L619) | M16 | Timing samples · `tools/bench/playback_probe.adb` | M17-A1–A5 |
| [M17.3](../movies_implementation_plan.md#L622) | M16 | Rendering improvements · `../videolib/src/videolib-rendering.adb` | M17-A1–A5 |
| [M18.1](../movies_implementation_plan.md#L631) | M15–M17 | Staging · `tools/src/package_release.adb` | M18-A1–A5 |
| [M18.2](../movies_implementation_plan.md#L633) | M15–M17 | Installer checks · `tools/src/check_install.adb` | M18-A1–A5 |
| [M18.3](../movies_implementation_plan.md#L635) | M15–M17 | Hosted and native jobs · `.github/workflows/ci.yml` and `.github/workflows/verify.yml` | M18-A1–A5 |
| [M19.1](../movies_implementation_plan.md#L644) | M0–M18 | Documentation and quality · `docs/TESTING.md` | M19-A1–A6 |
| [M19.2](../movies_implementation_plan.md#L647) | M0–M18 | Build and test gates · `tools/src/release_check.adb` | M19-A1–A6 |
| [M19.3](../movies_implementation_plan.md#L649) | M0–M18 | Evidence and status · `tools/src/release_report.adb` | M19-A1–A6 |
