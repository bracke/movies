# Verification

Use the [locked sibling sources and integration patches](DEPENDENCIES.md#hosted-ci) in a stable workspace. Prepare the Videolib fixtures listed in tests/fixtures/MANIFEST.md. No network media is needed. From the Movies root run

    alr -n build --validation
    alr -n --chdir=tests build
    alr -n --chdir=tools build
    tools/bin/release_report --tests
    tools/bin/check_all --require-tests
    tools/bin/release_report --self-test
    alr -n exec -- gprbuild -p -P tools/benchmark.gpr
    tools/bin/timeline_probe
    tools/bin/clock_probe
    tools/bin/lifecycle_probe
    tools/bin/release_report --api
    tools/bin/release_report --proof
    bin/movies --headless-smoke
    bin/movies --headless-gui ../videolib/tests/fixtures/generated/y4m_bars_420_32x24.y4m

The lifecycle probe is Linux-only. It runs one warmup followed by 1,000 cycles of opening, pausing, exact seeking and stopping a silent Y4M file. Every 50 cycles it checks /proc/self/fd and /proc/self/task against the warmed counts. CI allows three minutes. This measures resource counts for this player path. It does not measure heap retention or graphics resources.

The headless GUI exercises tab creation, wraparound shortcuts, pointer selection, closing, reopening,
context menu actions, accessible controls and 96 tabs at narrow width. The lifecycle test
switches away from a paused seekable source with history disabled. It verifies the restored frame time,
queue occurrence, playback speed, repeat mode, external captions and rejection of an old session command.

The movie tabs group also checks saved queues across controller restarts, invalid documents, stale revisions, reorder operations, transfer acknowledgement, opt-out and deletion. The live smoke uses a temporary configuration directory with an isolated peer to exercise both sides of the transfer protocol. For a desktop check, open two Movies windows, drag a tab into the second window and check its queue before and after the move. Then detach it with Ctrl+Shift+N. Verify an unresponsive destination leaves the source tab intact.

The 20 groups cover desktop history, variable frame rate track switching, asynchronous folder changes, viewport geometry, seek pixel hashes, malformed media, overlapping subtitle boundaries, settings limits and persistence, byte equality of the direct and reference renderers, command validation, media fixtures, playback, navigation and the headless interface. See BENCHMARKS.md for continuous playback sampling.

For the expanded playback probe, build transition_probe.adb with tools/benchmark.gpr. Generate obj/multitrack.mkv with tools/bin/track_fixture if absent. Run tools/bin/transition_probe with a working output device. It checks the eight speed settings, mid-stream pitch and balance settings, signed delay and return to normal speed with repeat. The Audiolib playback tests check the frequency of a generated tone with both stretch modes.

To check the interface, select three files by Ctrl-click and Shift-click, submit with Enter, then append two with A and Ctrl+Space. Press Ctrl+4 while playing, right-click a track and compare the selected track after reopening the inspector. In F3 assign Ctrl+Alt+P to Open and check that Ctrl+P still opens command search. Test Ctrl+, at 150% with each language and verify the footer buttons by keyboard and pointer. The Windows and macOS device tests must enumerate distinct devices and verify switching, removal and restart on their native runners.

The test action runs AUnit and propagates failures. CI matches every named registration against alire/alr_test_local.log and requires nonzero totals with zero failures and errors. The GUI probe needs fonts and tests the dispatcher, layout, accessibility nodes and submission batches without opening a window. The following commands need a working sound device and, for the live lane, a Vulkan-capable desktop with GLFW access.

    bin/movies --audio-smoke ../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv
    bin/movies --live-smoke ../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv
    tools/bin/check_coverage --live
    alr -n build --release
    tools/bin/package_release --stage
    tools/bin/package_release --deb
    tools/bin/release_report
    tools/bin/release_check

Smoke exits are 0 for pass, 1 for failure and 77 for unavailable window services. A required skip blocks acceptance. Live smoke uses a short test signal and checks a real framebuffer readback, audio state and transport changes. The device probe reopens the default sink, waits for acknowledgement, and verifies a paused selection and timestamp through eight resizes and quarter turns followed by both fullscreen transitions. Each readback compares up to 25 unobscured pixels against the source, resolving nearest-neighbor samples at texel centers when enlarged. All RGB channels must agree within two levels under one consistent swapchain channel ordering per frame. The separate device probe switches between USB and HDMI outputs. See BENCHMARKS.md. Use a short seekable clip with a visible pattern and sound. Human listening and sustained sync measurements are separate. The measurement counts executable lines reported by gcov under the application src directory. It excludes dependencies, generated configuration, test and development tool code. The coverage command rebuilds with gcov instrumentation, runs tests, CLI negatives and probes, and applies the 90% gate. Omit --live for a partial measurement. Rebuild normally before staging. Coverage and release summaries go to obj/coverage.txt and obj/release.tsv. The development release checker must fail while acceptance remains open.

The staging command copies the application and resources to obj/package and runs its version command there. Platform options --linux, --macos and --windows invoke project_tools native packagers. On Linux x86-64, --deb builds a development package directly with dpkg-deb and dpkg-shlibdeps. The combined --linux route needs nfpm, dpkg-shlibdeps and objdump. Windows needs Inno Setup and MSYS2 ldd on PATH. The staging tool bundles resolved runtime DLLs except Windows system libraries and the driver-provided Vulkan loader. Review the resulting payload before distribution. macOS needs the native Apple toolchain and Homebrew Vulkan stack. Stage and audit runtime dependencies before attempting distribution.

The three release_report producer commands run AUnit, GNATdoc and GNATprove. Each hashes the build inputs before and after the command and writes the input and output digests beside its artifact in a .inputs file. Only a successful live coverage run records coverage evidence. The inventory includes Movies, local pinned source trees, project files, Alire lockfiles, runtime resources, CI configuration and verification tools. Build all three Alire roots first. Regenerate evidence whenever the inventory changes. Keep each .inputs file with its output.

## Languages

Run the headless GUI check above for each of `en da de ar es fa fi fr he it nb nl pt sv ur yi`
with `LC_ALL` set to the code followed by `.UTF-8`. Compare the first line of `--help` with that
language's help entry. Check an unsupported locale for English fallback.
In Ctrl+, choose a different language, restart and verify that the choice overrides the system.
Check audio and subtitle preferences independently. With Arabic, Persian, Hebrew, Urdu and Yiddish,
check that the palette close button is on the left and responds to clicks. Check the timeline,
tab insertion and accessibility bounds against the mirrored controls. Video and preview pixels
should keep their orientation. Switch back to English and check that layout resets.

## Public API documentation

Run `tools/bin/release_report --api` after building the tools. Open `obj/api/index.html` to browse the
application packages and the Evidence_Inputs verification library. The hosted Linux build also retains
the generated pages in its build artifact.

Use a file-level `@summary` and a separate description immediately inside each package declaration.
Leave a blank line before the first member's documentation. With GNATdoc's leading comment style, the
inner description supplies the rendered package overview. Document parameters, results, record fields,
enumeration literals, exceptional conditions, ownership and state transitions where applicable.

The source check requires a summary and checks public parameter and return tags. The API producer
enables GNATdoc warnings, rejects undocumented entities or sources skipped for missing dependencies,
and checks the index for every specification in `src` and `tools/src`. A successful run records
the index digest. Review the rendered pages for accurate contracts and formatting.

## Review records

The report requires reviewed evidence in [playback](PLAYBACK_ACCEPTANCE.md), [installation](INSTALL_ACCEPTANCE.md) and [milestones](MILESTONE_ACCEPTANCE.md) for sustained playback, native installation and full milestone acceptance respectively. Each review must identify the accepted version with the line `Accepted version VERSION` and the reviewed build with `Accepted inputs SHA256`. Use the digest printed by release_report after reviewing that exact build. Add one line per reviewed result in the form `ID PASS evidence-reference`. Use `playback` for sustained playback, `Linux`, `Windows` and `macOS` for installations and each of the 101 acceptance IDs from the plan for milestones. Missing, skipped, duplicate or unreferenced results block that gate. The report hashes the review documents. The reviewer must verify measurements, platform scope, artifact identity and approval.

## Linux export fault injection

After building tools/benchmark.gpr, run each command from the project root. The trace must show the injected fault on the PNG write. The probe checks the return status, the absence of a published file and temporary file cleanup.

    strace -o obj/export-enospc.log -e trace=write -e inject=write:error=ENOSPC:when=1 tools/bin/export_probe
    strace -o obj/export-eio.log -e trace=write -e inject=write:error=EIO:when=1 tools/bin/export_probe

On Linux, build replace_probe.adb with the same project. Delay publication so a competing writer takes the name, then inject a publication error with the name still free. The first run checks the competing file and retained original by identity. The second checks restoration and directory cleanup.

    strace -f -o obj/replace.trace -e trace=renameat2 -e inject=renameat2:delay_enter=1s:when=3 tools/bin/replace_probe
    strace -o obj/restore.trace -e trace=renameat2 -e inject=renameat2:error=EIO:when=3 tools/bin/replace_probe --rollback


## Linux assistive technology

On 2026-12-29 a private Xwayland display and D-Bus session ran Orca alongside the validation build with separate temporary settings. Start Orca with speech and braille output disabled and a debug log. Open the generated mkv_raw_laced_8x6.mkv fixture with --paused, enumerate the desktop with orca -l and inspect the Movies window using AT-SPI. Request focus on Info, query the focused state and perform its first action. Read the updated inspector.

Orca identified the Movies window as the parent of Info and logged the focus event. The AT-SPI client read sixteen buttons, the playback slider and Ready status. Both focus and activation succeeded. The updated tree included the timestamp and Matroska metadata. The local logs are obj/orca.log and obj/atspi.log. The host emitted warnings about the relation set signature and the Surface interface. No speech output, braille device or other platform was evaluated.

## Quality tooling

Run from the root with obj present. Initialize the local registry once. Commands assume project ID 1 from an empty registry. Use the ID printed by project add.

    export ADA_QUALITY_DATABASE="$PWD/obj/quality.db"
    export ADA_QUALITY_POLICY="$PWD/../ada_quality/quality-policy.toml"
    ../ada_quality/bin/ada-quality database init
    ../ada_quality/bin/ada-quality project add "$PWD"
    ../ada_quality/bin/ada-quality doctor --project 1 --json
    ../ada_quality/bin/ada-quality check --project 1 --dry-run --json
    MOVIES_QUALITY_PROJECT=1 tools/bin/check_coverage --live
    ../ada_quality/bin/ada-quality check --project 1 --json
    ../improve/bin/improve findings --config quality/improve.toml --state obj/improve.db --project 1 --format json
    ../improve/bin/improve projects --config quality/improve.toml --format json
    ../quality_manager/bin/quality-manager --config quality/quality-manager.toml --format json doctor

With MOVIES_QUALITY_PROJECT set, the coverage tool checks the registered checkout and compares the source and toolchain fingerprints before and after the live run. It requires a gcov entry for every application source except the two declaration-only specs movies.ads and movies-localization.ads. It writes the owner tool's production inventory to coverage/gcov-summary.txt. Rebuild normally before packaging. Run Improve planning against the same source revision with tools/bin and tools/obj outside the tree. Improve's default inventory includes those directories and its per-file bound rejects large benchmark executables.

The configuration uses local development storage and dry-run coordination. No task publication or unattended execution is required.

## CI

Movies CI runs on every push, pull request and manual dispatch using GitHub-hosted Linux, Windows, Intel macOS and Apple Silicon runners. It creates an isolated Alire environment to parse the application, tests and tools without resolving sibling pins. It compiles Movies.Timeline with assertions and overflow checks and compares 50,304 seek positions against a wider integer calculation. Extreme offsets exercise saturation.

Verify Movies runs native builds, packaging and desktop tests on pull requests targeting main,
pushes to main, v* tags and manual dispatch. Pull requests use read-only repository permissions and
skip distribution uploads and installation. Successful builds on main, tags and manual runs feed the
disposable installation matrix. Sustained tests run on manual dispatch and v* tags.
On Windows failures, CI retains available executables and test logs for three days. Keep write access to main and release tags restricted to trusted maintainers.

All jobs run on disposable GitHub-hosted Ubuntu 24.04, Windows or macOS machines. Apple Silicon uses GNAT 15.3.1 with the pins adjusted in disposable manifests. The other platforms use GNAT 15.2.1. The prepare action installs system libraries, checks out the public commits in ci/siblings.lock and applies the three Movies integration patches to those temporary copies. It generates the synthetic Videolib fixtures from Ada. No runner needs preinstalled project checkouts.

The raw CLDR, Unicode and time zone cache is shared across operating systems. Its key covers the source
manifest and all three downloaders with CRLF normalized. Generated runtime data is cached separately
by OS, CPU architecture, i18n revision and upstream key.

Before Linux packaging, run both metadata checks offline.

    desktop-file-validate share/applications/movies.desktop
    appstreamcli validate --no-net share/metainfo/org.movies.localplayer.metainfo.xml

The Linux installation test checks the installed AppStream identifier and launcher and verifies
that removal cleans up the metadata, desktop entry and icon.

The hosted suite uses `check_all --suite-fixtures` to validate all 12 suite inputs. It omits the separately encoded 1080p benchmark file, which the full local and release checks still require. The desktop jobs use Xvfb and PulseAudio on Linux and configure software Vulkan on Windows and macOS. Virtual output does not establish physical display, speaker or hotplug acceptance. A failed or unavailable device check remains visible separately from the package build. All four builds run the manual clock cases. Linux also runs the export fault probes, generates public documentation and runs the timeline proof.

Each successful native build runs `tools/bin/package_release --downloads` after the build checks. The command stages the release executable and resources, verifies the version, runs the headless smoke and creates a fresh `obj/package/downloads` directory. Move any prior downloads aside before rerunning. The workflow uploads only that directory with the OS, architecture and commit in the artifact name. Development artifacts provide no release sign-off.

* Linux x86-64 requires a Debian-style multiarch installation with libglfw3, its copyright notice, binutils, patchelf, squashfs-tools with Zstandard, dpkg-shlibdeps, tar and curl. Use the workflow's pinned nFPM and the 20251108 AppImage type 2 runtime and LICENSE in `obj/ci-pack`. Put nFPM on PATH. The tool verifies both runtime files against SHA-256, copies GLFW and notices, sets a relative library path and starts the finished image twice with `--appimage-extract-and-run`. The output also includes DEB, RPM and tar.gz.
* Windows requires Inno Setup, ldd and 7z on PATH. The ZIP is integrity-tested and contains the same staged tree as the installer.
* macOS requires the native DMG tools and the Vulkan stack. The archive step mounts the DMG read-only, runs the bundled executable's headless smoke, archives Movies.app with its frameworks and detaches the image.

Live smoke and window timing probes start at 480 × 320 logical pixels to keep the initial viewport
consistent on software renderers. The smoke probe still tests eight resizes and fullscreen transitions.
Interactive launches use the saved window geometry.

The Linux virtual sink stays active between clips. The hosted desktop setup exports
`MOVIES_TIMING_LATENCY_MSEC=200` for the transition, playback timing and window timing probes.
The short audio and device-switch tests use the default buffer. For local virtual-sink coverage,
set the same variable before `tools/bin/check_coverage --live`. For standalone timing probes,
set `PULSE_LATENCY_MSEC=200` on those commands only. Keep the 80 ms limit and all frame checks.

The sustained Linux job generates a fresh 30-minute local AVI with a silent PCM track. It records wall time, video PTS and device position, then repeats through the Vulkan window with a separate 32-minute timeout. Both CSV files are uploaded even on failure when available. See BENCHMARKS.md for criteria. A desktop job separately verifies the Vulkan presentation path.

The installation matrix uses a separate fresh GitHub-hosted machine for each platform. Each runner verifies the checksums of the build artifact, installs its native installer, checks the installed version, opens the PCM fixture headlessly and with Vulkan and audio, then removes the application and checks the input digest and a settings file seeded before installation. Discard the runner after the job, including on failure. The installation tool refuses to run outside its explicit CI environment. CI retains build logs, Linux proof and API output, live coverage and native package artifacts.

Development packages include the UTC commit timestamp and short SHA in their filenames via `MOVIES_BUILD_ID`.
Tag builds require `v` followed by the exact alire.toml version and omit the development identifier.
Linux generates the extra offline 1080p input for the tag release check.
A tag push requires portable checks, native builds, reviewed release evidence, live desktop tests,
sustained playback and installation tests before publication. The release job verifies the tag commit,
checks the ten expected packages against the four platform manifests and publishes them with SHA256SUMS.
Manual dispatch never publishes a release.

## Additional Linux checks

Use a private HOME and authenticated Xwayland display with an independent D-Bus session. The generators below use exclusive creation. Reuse the files if their digests match tests/fixtures/MANIFEST.md.

    tools/bin/track_fixture
    bin/movies --live-smoke obj/multitrack.mkv
    tools/bin/transition_probe
    tools/bin/soak_fixture --short
    tools/bin/window_probe --short
    (ulimit -v 2097152 && /usr/bin/time -v timeout 60 tests/bin/movies_tests)

The headless GUI exercises context targets, keyboard and pointer activation, palette filtering by identifier and shortcut, UTF-8 and word deletion, empty results, wheel and page navigation, accessible activation, close-button dismissal and queue occurrence targeting. On a desktop, open a paused clip, right-click the picture, then the audio controls. Check that the command list changes. Click outside to dismiss without playing. Press Ctrl+P and type open_file, then Enter. Escape should return from the picker. Right-click a queue occurrence and move it independently of the active occurrence.

The bounded run completed 18 groups in 3.37 seconds with 64,116 KiB peak RSS. The multitrack smoke requires both audio and both subtitle tracks and the second caption at zero. It checks readback again after resizing, rotation and fullscreen. On the keyboard path, open paused, play briefly, pause, press Home, U, K and Ctrl+4. Check the English audio and mixed German and Hebrew cue. Escape, K and Ctrl+4 should restore the Danish cue. Exercise settings with `Ctrl+,`, Down, Right and Escape. Use F11, Escape, Ctrl+W and Q for fullscreen, restore, close and quit. On a private KWin display, minimize and restore the window, resize to 472×300 and 1120×700 and quit. The Linux probe observed both window states and sizes.

For slow input, put a temporary copy of the multitrack file in the private home and run from there with the application on PATH.

    strace -f -o open.trace -P "$HOME/-Blå 片.mkv" -e trace=read -e inject=read:delay_enter=8s:when=1 movies --paused -- '-Blå 片.mkv'

Open and dismiss settings while AT-SPI reports Opening. Verify Ready after the delay. Repeat with 6s, press Space once Ready and open settings during the second delayed read. Escape should return to playback. Pause and quit. The traces showed two delayed reads and the expected Playing and Paused states. This caught a timeout that started before the player had finished opening.

For desktop entry tests, use a temporary applications directory, XDG data and config roots. Use the same leading-dash name above and a second copy named Ö 幕.webm. With da_DK.UTF-8, open both after -- and activate Next. Check Klar, Back enabled and Next disabled. With de_DE.UTF-8, run gio launch on the desktop file and the absolute first path. Check Beendet. Register movies.desktop only in the temporary MIME database for video/x-matroska and run gio open on the path with English selected. Check Ended. Local runs passed all three cases.

For the audio stall check use an isolated PipeWire instance with a fresh runtime directory and Pulse socket, WirePlumber policy only and a null sink. Verify the socket belongs to the test server. Run tools/bin/stall_probe and wait for READY. Suspend only the private pipewire-pulse process for three seconds, then resume it. The player reported Failed and Timed_Out after 2.149 seconds. In a separate transition run, pactl list short sink-inputs showed 8 kHz before switching and 16 kHz on each later restart.

For Vulkan error injection use the validation build with VK_INSTANCE_LAYERS=VK_LAYER_KHRONOS_validation. Run gdb -nx -batch on bin/movies --live-smoke obj/multitrack.mkv. Set language c, break vkQueuePresentKHR, ignore the first four hits, run, verify the Guikit stack, return (int)-4 and continue. Repeat with vkQueueSubmit and six ignored hits. Both runs reported failure with exit code 1, zero remaining device bytes and blocks, and no validation errors. The test simulates the driver return code. It does not physically disconnect a GPU.

## Exact audio output

Use the isolated null sink from the stall test with the private server running throughout. Confirm that movies_ci.monitor belongs to that instance and is its only source. Record only this synthetic output. Start the monitor, run the playback probe after 300 ms, allow 300 ms after it returns, then stop the monitor. Use a fresh temporary directory for the raw file.

    parec --latency-msec=10 --process-time-msec=5 --device=movies_ci.monitor --format=s16le --channels=2 --rate=48000 --raw > "$HOME/probe.raw"
    tools/bin/playback_probe ../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv
    tools/bin/check_signal "$HOME/probe.raw"

The checker compares each value with Videolib_Fixtures.Audio_Interop.Signal and permits silence only before and after the 9,600 stereo frames. It rejected the original gapped output at sample 18,944 and passed five consecutive runs after the drain change. Both smoke modes now require an observed device position of at least 80 ms. Use a clip with enough audio for that check. The live smoke deliberately changes devices during playback, so use the uninterrupted playback probe for waveform comparisons.

The live coverage tool validates the generated multitrack and short AVI digests before using them. The sustained job checks its generated AVI with tools/bin/check_all --require-soak before playback.

## Release checker failure cases

In a disposable copy with a working check_all, original AUnit log and fixture access, seed each fault separately and run tools/bin/release_check. Restore that input before the next case. Inspect both exit status and the affected gate because other gates can already be blocked. Tested cases include reducing gcov line percentages to ten, moving the catalogue aside, appending a stale row to docs/bindings.txt, changing Failed Assertions to one, recording macOS SKIP in an installation review and removing access to the fixture root. Each failed at the expected gate. Four additional checks rejected an empty proof report, reduced proof count, flow error and unproved checks. Adding an unrelated DLL to the staging directory also stopped packaging without deleting the file.

## Linux window icon

Validate the launcher with `desktop-file-validate share/applications/movies.desktop`. Launch Movies from outside the source directory. On X11 or Xwayland, run `xprop -name Movies WM_CLASS _NET_WM_ICON`. Check that the class matches `StartupWMClass=movies` and that the property contains the 128×128 film reel with transparent corners. Repeat with the extracted package to check resource lookup.

## Desktop features

Run `alr -n exec -- gprbuild -p -P tools/benchmark.gpr make_icon.adb` and `tools/bin/make_icon` to regenerate the macOS film reel from the launcher SVG. The bundle should contain Contents/Resources/movies.icns and Info.plist should name it. The macOS live smoke sends the fixture through the GLFW delegate. Also check Finder launches and drops with two local clips on the Dock while the player is running.

Activate New Window from the launcher with a movie open and confirm the original movie stays open. Under Ctrl+, use Up from Theme to reach Clear history on save. Escape must leave the saved records unchanged. Save a draft and reopen it to check the one-time switch resets. Toggle the icon style separately from the window color theme. Inspect the accessible settings tree for labeled stepper actions, checked states and footer controls.

## Desktop history

Use a disposable session bus, config directory and XDG data home. Launch Movies paused on a local clip and verify that no path is offered until H enables history. On KDE check Activity Manager for the movie and its parent under the movies application ID. C must remove both while retaining unrelated applications' entries. Repeat with H to disable recording and close immediately. On other Linux desktops install the launcher in the test system applications directory and inspect the generated desktop actions. Launch the folder action and verify the picker directory, then launch the movie action. Include spaces and a literal percent sign in the path. Verify that quitting directly after C removes the paths from the generated launcher.

## Review regressions

The controller suite checks a saved bookmark after clearing history or withdrawing consent, explicit navigation after a clear, two queued relative seeks, consecutive rate steps, and re-enabling an external subtitle. The headless GUI checks cancellation of a pending batch and rejects modified F4, stray release and opening double-click events. Linux desktop tests isolate the launcher files and exercise an unavailable KDE bus.

Build tools/benchmark.gpr and run tools/bin/make_icon to regenerate both native icon files from the reel SVG. On Windows the Alire pre-build action embeds GLFW_ICON. The installer uses the same ICO and the disposable installation check inspects the installed executable.

To check freshness in a disposable build, run the three producers, save the release report, change an application source and rerun the report. The API, AUnit and proof rows must all become BLOCKED. Restore the exact input and change only the AUnit log. Only the test row should lose its previous pass among those three.

## Window and tab regression

Run the tab group and headless GUI probe with the generated Y4M bars. Open 96 tabs, check that
the plus action remains available and scroll the strip. Close a middle tab, exit, restart and
verify that Ctrl+Shift+T restores its position. The live transfer probe supplies overlapping
peers and checks that the preview clears when the pointer leaves.

With isolated configuration and history and restoration enabled, start two windows. Give the
second window a different queue and an empty tab. Quit both, launch without arguments and check
that both windows return paused. Drag into the first half of the first destination tab and check
the gold line and resulting order. Clear history while the second window is open. Close it and
check that its old queues do not return on the next launch.
