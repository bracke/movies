# Milestone acceptance for 0.1.0-dev

**Review pending.** The [release report](RELEASE_REPORT.md) records the automated results for `0078d45`.
The checker requires an exact input digest and a reviewed result for each criterion.
The historical entries below cover 91 of 101 criteria. None carries current build approval.

The Linux release checker accepted five automated results for this build. The [short playback
checks](BENCHMARKS.md#short-playback-checks-on-2026-12-29) include 75 submitted frames and
a 7.25 ms peak offset. M7-A3 and M17-A2–A3 still require sustained measurements.
[Portable CI](https://github.com/bracke/movies/actions/runs/52589863835) passed on all four targets.
M18 still requires installer and playback evidence for each target.

## Ten criteria without a recorded pass

| Criterion | Evidence still needed |
|---|---|
| M7-A3 | Stable memory during prolonged playback and return to baseline after close |
| M17-A2 | Performance and resource limits from M0 met on the reference workload |
| M17-A3 | Sustained clock drift and audio/video offset within tolerance |
| M18-A1 | Clean install, start, open and uninstall on each claimed platform |
| M18-A2 | Actual video display and audible sound on each claimed platform |
| M18-A5 | Original media and user state preserved through installation and removal |
| M19-A1 | Reviewed evidence for every mandatory milestone |
| M19-A4 | Live graphics and audible playback validation |
| M19-A5 | All mandatory checks passed with no required test skipped |
| M19-A6 | Complete release artifacts and documented limitations |

See the [playback review](PLAYBACK_ACCEPTANCE.md), [installation review](INSTALL_ACCEPTANCE.md)
and [review format](TESTING.md#review-records). Recheck each historical result before adding it
to a build-specific review. Keep earlier measurements separate from current approval.

## Historical Linux evidence

These results cover individual criteria on Linux x86-64 on 2026-12-29.
The paths refer to the development workspaces used for those runs.

### Integration and foundation

> M0-A1 PASS obj/final-build.log records the validation and release builds against the development pins. The application, AUnit suite and tools link against their actual dependencies.

> M0-A2 PASS The live and audio probes passed with interop/audio/mkv_raw_pcm_s16le.mkv. RELEASE_REPORT.md records the device and framebuffer check scope.

> M0-A3 PASS tools/bin/check_all compares the complete output of movies --formats with all 127 rows in docs/bindings.txt. The comparison passed.

> M0-A4 PASS DEPENDENCIES.md gives the local revisions and roles. The Linux ldd inspection of bin/movies found Vulkan, GLFW, GL/X11, system runtime libraries and the host NX EGL preload. No foreign media decoder was linked.

> M0-A5 PASS DEPENDENCIES.md records the owner and checks for the unresolved file, device, timing, accessibility and graphics contracts.

> M1-A1 PASS obj/final-build.log and alire/alr_test_local.log record the builds for the application, test suite and tools.

> M1-A2 PASS In an isolated copy, negating the Smoke assertion in Transitions produced 12 successes, one failure and no errors. The test action returned 1 and root alr test failed. See obj/negative-test.log. The original 13 groups passed without that change. The subsequent suite includes a fourteenth group for malformed inputs and cue boundaries.

> M1-A3 PASS In the same copy, tools/bin/check_all failed separately for a 140-column line, a missing Length parameter tag on Scale and a removed settings bounds registration. The restored inputs passed.

> M1-A4 PASS bin/movies --version emitted Movies 0.1.0-dev. The help output listed the usage, probe modes and default keys. The version matched the extracted Debian launcher.

> M1-A5 PASS With DISPLAY and WAYLAND_DISPLAY unset, the version, help, headless smoke and headless GUI on the silent Y4M bars fixture passed. The application uses no physical output in those modes.

### Playback and persistence

> M2-A1 PASS State and time checks every Phase and Action combination against a table of expected availability for a fully capable session, plus invalid capabilities, stale commands and bounds. Headless controls confirms disabled actions leave the player stopped.

> M2-A2 PASS The transport tiles use the same shortcut IDs and availability function as the menu. Dispatch routes pointer, keys and accessibility activation through the same command executor. Headless controls compares every tile and exercises these routes.

> M2-A3 PASS State and time rejects relative seeking without a position, saturates unknown-duration seeks and clamps known zero duration. GUI dispatch requires a positive known duration for percentage seeking.

> M2-A4 PASS State and time rejects an old session and generation. Controller lifecycle refuses a retained screenshot after seeking. Latest preview discards old requests.

> M2-A5 PASS tests/src/movies_tests.adb covers the manual clock and command availability. Movies.Commands.Smoke freezes the simulated device position on pause and rejects stale generation commands.

> M3-A1 PASS The real frame fixtures group in alire/alr_test_local.log decoded raw Y4M, raw AVI and QuickTime, MJPEG, VP8, VP9 and FFV1 and checked the dimensions.

> M3-A2 PASS RELEASE_REPORT.md records the successful combined Linux Vulkan readback and Videolib sound output probe with Matroska PCM.

> M3-A3 PASS The generated Matroska test identifies a third unsupported codec and exposes only the two playable tracks for selection. Media limits and cue boundaries checks exact malformed and truncated results.

> M3-A4 PASS Lifecycle probe checks quiescent descriptors and threads after interrupted opens, failed replacement with an unknown format, cancellation, close and shutdown. The original generation and picture survive a failed candidate.

> M3-A5 PASS The real frame fixtures group and the headless GUI exercise decode through Movies.Media. The extracted Debian launcher passed with the raw Y4M fixture.

> M5-A1 PASS BENCHMARKS.md records the two-hour manual-clock runs at 24, 30 and 60 fps and variable frame intervals. All 1,000,804 frames matched their expected timestamps.

> M5-A2 PASS The USB and HDMI test sampled the presentation and device clocks. Pause cleared the device clock, marked the output inactive and froze the picture for 100 ms. The resumed device position was within 80 ms of that picture.

> M5-A3 PASS The Linux transition probe measured ten moving frame and device positions at each of eight rates from 0.25× to 4×. The first run peaked at 47 ms across speeds and 56.1875 ms when including manual adjustments. Three repeat runs peaked at 74.9375 ms overall. See BENCHMARKS.md.

> M5-A4 PASS Stop flushes the output before closing it. The device probe observed no active output or retained presentation after 150 ms. On replay the drain succeeded with final video at 2,960 ms and output at 3,000 ms. The private PipeWire monitor test also verified every sample of the stereo signal through its final partial buffer in five consecutive runs.

> M5-A5 PASS A private PipeWire server was suspended for three seconds after the first advancing clock sample. Movies reported Failed with Timed_Out and no active sound in 2.15 seconds. The probe exited normally after the server resumed.

> M4-A1 PASS The headless GUI exercise builds windowed and fullscreen submissions at 480×270, 960×540 and 1440×810 with controls visible and hidden. It tests framebuffer layouts at three scales. Physical high-DPI monitors remain unverified.

> M4-A2 PASS The Linux live smoke compared color samples from the real Vulkan framebuffer against the presented PCM fixture image in windowed, resized, fullscreen and restored states. See TESTING.md.

> M4-A3 PASS The KWin test in TESTING.md observed Iconic followed by Normal, verified both new window dimensions, sent Q and waited for process exit zero. The live smoke separately checks post-resize pixels.

> M4-A4 PASS Headless controls opens the picker by pointer and keyboard and verifies both routes to close media by waiting for Empty.

> M4-A5 PASS The delayed read in obj/slow2.log blocked the media worker for eight seconds. The GUI opened and dismissed the settings panel before the file became Ready.

> M6-A1 PASS The seek pixel hashes group compares three decoded 16×16 planes with hashes of the original gradient payloads at frames 0, 1, 6 and 7, including an exact seek one nanosecond before frame 6 and a backward step after the end boundary.

> M6-A2 PASS Seek pixel hashes checks the MPEG-4 B-picture fixture by seeking in reverse and comparing luma hashes and timestamps with the first five presentations. The variable frame rate test verifies 35 and 65 ms intervals. The channel and preview tests each issue 100 requests and check the final target.

> M6-A3 PASS The transition probe steps from 1,960 to 2,000 ms and checks that the new generation drops the old clock and cue, changes the decoded pixels and matches the clean image. The reverse step restores the cue. The device probe also checks advancing output after a 400 ms seek.

> M6-A4 PASS The latest preview group requested 100 previews while a separate session held the first frame. The active session returned Would_Block until its own clock advanced, then presented the next expected timestamp. Rotated previews and cache hits left its sequence intact.

> M6-A5 PASS The one-packet scan budget returned Over_Limit with a null picture. State and time checks missing capabilities, unknown position and unknown duration. The GUI blocks the scrubber without a positive duration.

> M7-A1 PASS The live smoke checks readback against the RGBA frame at eight window sizes over two complete cycles of quarter turns. Real frame fixtures independently checks the RGBA rotation.

> M7-A2 PASS Each Linux resize coincided with a new rotated upload. All eight reached the new framebuffer width and passed the color checks. Fullscreen and restoration also passed.

> M7-A4 PASS Live scrubbing submitted vertices from the video texture, icon atlas preview and text atlas together. Both fixtures passed Vulkan presentation with no icon upload error.

> M7-A5 PASS With Vulkan validation enabled, simulated VK_ERROR_DEVICE_LOST at queue submission and separately at presentation after submission. Both live runs exited 1, with no validation errors and zero retained device bytes and blocks. See TESTING.md for injection points and in-flight close checks.

> M8-A1 PASS Real frame fixtures converts an 8 by 6 source to a 16 by 6 display. Navigation and resume checks all four orientations. Viewport geometry covers portrait and odd sizes.

> M8-A2 PASS The viewport geometry group tests all six modes across 10,584 combinations of source and destination dimensions. Fit stayed within the clip, fill covered the clip, and fixed zoom used exact integer scale.

> M8-A3 PASS The Linux live probe froze playback, captured the session and generation, timestamp, occurrence and audio/video indices, and compared them in fullscreen and again after restoration. Both readbacks showed visible content.

> M8-A4 PASS Headless controls tests Tab and reverse Tab, menu and scrubber focus, Escape during drag, reserved keys and conflicts. The Linux keyboard test in TESTING.md used the actual event callbacks.

> M8-A5 PASS The viewport geometry group returns an empty rectangle for zero-area surfaces and checks one-pixel and extreme aspect ratios. The live loop suppresses drawing below 240×180.

> M9-A1 PASS State and time tests the device gain and stored volume at all 101 levels for volume changes, mute and unmute. Synthetic track IDs 7 and 42 verify explicit selection and wraparound.

> M9-A2 PASS Linux playback used the default output and explicitly selected the USB soundbar, HDMI and USB again. The device probe verified advancing audio timestamps. See BENCHMARKS.md for signal and measurement details.

> M9-A3 PASS A rejected sink preserved the current USB output and generation. The transition probe switched from the 8 kHz track to the 16 kHz track. A separate PipeWire server recorded only 16 kHz stream inputs after the switch, including all restarts.

> M9-A4 PASS State and time checks unavailable device selection, unsupported rates, out-of-range volume and invalid audio track indices. The headless GUI checks disabled actions.

> M9-A5 PASS The device probe sampled advancing positions before and after seek, a change to 1.25 times normal speed, pause, resume and output changes. Peak sampled offset was 30.25 ms.

> M10-A1 PASS Media limits and cue boundaries checks four overlap boundaries. Controller lifecycle compares exact overlapping mixed-language text at 0 ms and 40 ms. The transition probe checks 1,960 and 2,000 ms, seeking, stepping, all rates and a repeat at EOS.

> M10-A2 PASS Media limits and cue boundaries checks long multilingual text, unsupported blink markup, UTF-8 boundaries and oversize rejection. The second embedded track rendered Grüße שלום in a 1280×800 fullscreen window.

> M10-A3 PASS Media limits and cue boundaries preserves a URL as inert text. Explicit external opens require regular local files. The player never resolves attachments or links in captions.

> M10-A4 PASS Linux full-screen readback passed with the mixed German and Hebrew cue on the second text track. The live test checks that the subtitle changes the clean pixels, survives eight rotations, and remains in the accessibility snapshot. AT-SPI read both track names and cues. Ctrl+S requests an announcement.

> M10-A5 PASS Track controls and preferences selected the external cue External while paused and verified that switching to the embedded track removed it. A Linux keyboard run switched embedded German and Danish captions and inspected the changed cue.

> M11-A1 PASS Navigation and resume uses two occurrences of the same file. Moving and removing the other occurrence preserved the active ID. Removing the active item in a stopped session prepared the neighbor without starting playback. The source remained present.

> M11-A2 PASS Navigation and resume observes playback of item 1, automatic transition to item 2 and the final Ended state with both entries retained.

> M11-A3 PASS Navigation and resume verifies that a malformed next item ends playback with a visible error under repeat queue. Removing its source and attempting manual navigation leaves the current occurrence and queue intact.

> M11-A4 PASS State and time inserts 132 descending chapters plus duplicates, negative, unknown and beyond-duration marks. It checks the 128-entry limit, both adjacent seek directions, missing position and nonseekable sources.

> M11-A5 PASS Variable frame rate video switch checks two generated Matroska video streams with Danish and English metadata. Switching at 100 ms advances the generation and changes pixels while preserving the timestamp. Cycling back restores the original pixels.

> M12-A1 PASS The real frame fixtures group distinguishes Matroska from RAW_VIDEO and AVC and checks the unknown frame rate marker. The controller lifecycle checks file size and engine memory charges.

> M12-A2 PASS The controller lifecycle decodes both PNG modes. Clean pixels and dimensions match the source frame. Visible pixels differ with an active cue and match the decoded captioned PNG.

> M12-A3 PASS The controller lifecycle and file boundary tests cover exclusive creation, aliases, failed writes and confirmation. A video cannot supply the PNG revision required for replacement. See SECURITY.md.

> M12-A4 PASS The capture test cancels before encoding. The Linux export probe received injected ENOSPC and EIO on its PNG write in separate runs. Both produced Io_Error with no destination or temporary file left behind.

> M12-A5 PASS The controller lifecycle retains a displayed image across a seek and verifies rejection of the old generation. The command queue also checks the generation again before releasing the image to the encoder.

> M13-A1 PASS Track controls and preferences quits with a paused Y4M frame at 40 ms and starts a fresh controller with the same state directory. The requested resume point, observed frame time, selected video, volume and mute are checked. History and revision separately verifies track identity across reordering.

> M13-A2 PASS History and revision rejects modified media. Navigation and resume handles missing entries and detects replacement between preparation and play.

> M13-A3 PASS History and revision rejects invalid preferences and malformed records and prevents clearing truncated history or a future schema.

> M13-A4 PASS History and revision opens a competing store under the writer lock and verifies that it cannot clear data. Restart ignores an abandoned partial temporary file. The next clear succeeds without overwriting that file.

> M13-A5 PASS History and revision disables recent access, resume and recording before enabling and clearing. Navigation and resume clears the picker. The fixture digest checks pass after the tests.

> M13-A6 PASS The settings bounds group rejects duplicate and reserved bindings, verifies that rejected maps are unchanged and exercises reassignment. The history and revision group verifies that bindings persist.

> M14-A1 PASS A Danish desktop run opened two Unicode names after -- including a leading dash. Next selected the second occurrence. CLI negatives reject a missing file. The live drop callback rejects 1,001 entries and opens a single fixture.

> M14-A2 PASS GIO launched the desktop entry and separately opened a Matroska file via the registered handler in an isolated profile. Both reached Ended. See TESTING.md.

> M14-A3 PASS Navigation and resume and the headless checks reopen the same local fixture directly. The fixture evidence check verifies its digest after playback.

> M14-A4 PASS Headless opens of an HTTPS URL, /dev/null, a nonexistent file and alire.toml returned failure. The regular-file checks also reject a directory and a final symlink. Media limits and cue boundaries checks unknown and unsupported content.

> M15-A1 PASS The catalogue check found one nonempty value for each of 159 keys in all three languages. The application uses no message arguments and rejects placeholder syntax in its catalogue check.

> M15-A2 PASS AT-SPI reported Klar, Beendet and Ended in Danish, German and English desktop runs. The inspector and fullscreen probes rendered mixed Latin and Hebrew text. Arabic locale fallback chose English. No RTL translation is claimed.

> M15-A3 PASS The Linux keyboard run opened paused, played, paused, sought to zero, selected the second audio and subtitle tracks, opened settings, entered and left fullscreen and closed the file. The inspector reported both selected tracks and the final status was Empty.

> M15-A4 PASS Headless controls checks focus, enabled actions, picker, transport, slider and list rows. The live Linux AT-SPI test focused Info and activated it to read the inspector.

> M15-A5 PASS TESTING.md records the Linux Orca session, output disabled, and protocol warnings. No other platform or speech output is claimed.

> M16-A1 PASS The bounded corpus run in TESTING.md completed all 18 groups including malformed media, subtitles and saved state in 3.37 seconds with peak resident memory of 64,116 KiB. No timeouts, skips or failures were recorded.

> M16-A2 PASS tools/bin/lifecycle_probe completed 1,000 silent player cycles, checking ten exact seek positions. At every 50-cycle checkpoint after frame release, Linux reported four descriptors including the directory scanner and one thread, equal to the warmed baseline.

> M16-A3 PASS Mailbox exercises Quit against each pending action and export shutdown before claim, during claim and after release. Folder changes covers cancelled work. The lifecycle probe interrupts open twenty times and the window probe verifies cleanup after the last submission.

> M16-A4 PASS Media limits and cue boundaries checks the exact status for truncated Y4M and GIF, malformed dimensions, resource overflow, unsupported chroma and unknown RIFF input. None publishes a picture. The export fault probe verifies both write errors.

> M16-A5 PASS tools/bin/check_all --require-tests verified all thirteen upstream SHA-256 digests in tests/fixtures/MANIFEST.md after the media tests and lifecycle run.

> M17-A1 PASS BENCHMARKS.md records the test machine, commands, probe scope and latency measurements.

> M17-A4 PASS Two delayed reads of six seconds each allowed Settings to open and close, followed by Playing and Paused. The paused fullscreen run averaged 0.4% of one CPU over five seconds. See TESTING.md.

> M17-A5 PASS BENCHMARKS.md documents the audio refill stall, missed video timestamps, timing changes and limitations. The data cover specific fixtures and exclude physical display scanout.

> M18-A3 PASS The extracted Linux launcher and dpkg control both reported 0.1.0-dev. From /tmp the installed layout resolved English, Danish and German help and fell back to English for ar_EG. The packaged catalogue, SVG and launcher matched the source files byte for byte. Headless Y4M and two Vulkan fixtures passed.

> M18-A4 PASS For the Linux package, readelf -d, dpkg-deb -f Depends and ldd showed the approved system graphics and C runtime closure, PulseAudio and DejaVu, with no missing libraries or foreign media decoders. The staging guard rejected development search paths. The rebuilt binary uses /usr/lib. See DEPENDENCIES.md.

> M19-A2 PASS obj/coverage.txt yielded 4,091 of 4,527 application lines, 90.36% in the recorded run. See TESTING.md for the measurement scope.

> M19-A3 PASS obj/proof/gnatprove/gnatprove.out reports 25 checks discharged by provers and two by flow analysis. SPARK.md describes the scope.
