# Preliminary latency measurements

On 2026-12-28 the Linux host reported Ubuntu 24.04.5 LTS, Ryzen 7 7840U, 32045224 kB MemTotal and the powersave governor. GNAT Native 15.2.1, Movies release profile, assertions and overflow checks enabled. Run from Movies.

    alr -n build --release
    alr -n exec -- gprbuild -p -P tools/benchmark.gpr
    tools/bin/benchmark

The default source is Videolib's benchmark/mjpeg_synthetic_1080p.avi, SHA-256 ae06cd1a34a3e584545a244523d312e921c02141a0b82d1f68507d7f70c47784. The program opens one session, seeks to zero five times, renders each result and shares it. No device or display is used. Values are wall-clock milliseconds.

| Operation | Baseline median | Direct fill median |
|---|---:|---:|
| Open (one sample) | 39.84 | 39.78 |
| Seek and decode | 33.02 | 30.06 |
| RGBA render | 122.52 | 109.17 |
| Share pixels | 52.33 | 11.19 |

These earlier measurements isolate the pixel sharing change. The following run on 2026-12-29 exercised direct rendering into Guikit storage on the same host. The benchmark checks each byte against the reference render and copy on each of five frames.

| Operation | Median ms |
|---|---:|
| Seek and decode | 55.38 |
| Reference render | 158.22 |
| Reference share | 15.71 |
| Direct parallel render including buffer fill | 10.41 |

All five comparisons matched. The improvement applies to pixel conversion. Decode, scheduling and GPU work have separate costs. Different runs varied with host load.

## Continuous playback probe

    tools/bin/playback_probe ../videolib/tests/fixtures/benchmark/mjpeg_synthetic_1080p.avi > obj/mjpeg.csv
    tools/bin/playback_probe ../videolib/tests/fixtures/interop/audio/mkv_raw_pcm_s16le.mkv > obj/pcm.csv

The probe starts Videolib.Players and renders each newly observed frame into a Guikit buffer without opening a display. It records wall time, conversion cost, frame timestamp, heard audio position and signed audio minus video in nanoseconds. Blank values indicate unknown positions. A serial gap means a publication was missed at the sampling point. Decoder drops and actual display latency require separate measurements.

The one-second MJPEG sample produced 30 frames with zero missed publications and a peak render time of 19.86 ms. The raw PCM Matroska sample produced four frames with zero missed publications. Three paired audio observations measured −14.83, −32.65 and −119.85 ms. The [fixture manifest](../../videolib/tests/fixtures/MANIFEST.md) specifies 200 ms of stereo 48 kHz PCM. The largest reading occurred at a video timestamp of 300 ms, beyond that audio interval. Only one paired sample lies strictly inside the audio interval. Sustained sync remains unverified. GPU transfer timing, underruns, peak memory and the 30-minute real playback run remain open.

## Two-hour manual clock

    tools/bin/clock_probe

The probe uses Videolib.Playback with an injected manual clock. It builds 2×2 Y4M frames in memory for constant rates and 1×1 GIF frames with alternating 20, 30, 50 and 60 ms durations for variable timing. Each run includes a final frame at exactly 7,200 seconds. Before every nonzero presentation time, a poll one nanosecond early must return Would_Block. At the deadline the decoded frame timestamp must match the independently calculated time.

| Cadence | Frames observed | Maximum timestamp error |
|---|---:|---:|
| 24 fps | 172,801 | 0 ns |
| 30 fps | 216,001 | 0 ns |
| 60 fps | 432,001 | 0 ns |
| Variable | 180,001 | 0 ns |

All four cases passed on 2026-12-29. These results cover video scheduling with a simulated clock. Audio hardware, window presentation and real-time decoding performance need separate tests.

## Linux device transition samples

On 2026-12-29 tools/bin/device_probe ran against obj/short.avi with the server IDs for a Dell USB soundbar and an HDMI output. Supply the two sink IDs reported by pactl list short sinks in that order. The probe uses no preference store. It checks advancing host timestamps and a matching output preference after each successful switch, generation stability and an I/O error for an invalid name, a frozen pause, and a maximum sampled absolute offset of 80 ms. The generated clip carries silent PCM. These samples do not establish acoustic latency or sustained sync.

| Transition | Audio minus video in ms |
|---|---:|
| Initial default | 18.375 |
| USB | 9.875 |
| Missing sink, retained USB | 12 |
| HDMI | 30.25 |
| Seek to 400 ms | 15.75 |
| Rate 1.25 | 9.84375 |
| Resume | 12.65625 |
| Return to USB | 11.875 |

The first run revealed that PipeWire could redirect an invalid name to the default device. Hostkit now checks the server's sink list before opening a named stream. The recorded run followed this change.

## Interleaved A/V fixture

The Ada fixture generator creates a new file exclusively. Use a fresh build directory or move an earlier generated fixture aside. The short and sustained checks use the same 32×24 raw BGR frames at 25 fps, with 320 mono signed 16-bit silent PCM samples at 8 kHz per frame.

    tools/bin/soak_fixture --short
    tools/bin/playback_probe obj/short.avi --short
    tools/bin/soak_fixture
    tools/bin/playback_probe obj/soak.avi --soak

Both checks write obj/playback.csv. They require every expected presentation timestamp, no publication gaps, device position samples on all but at most one frame, a peak absolute offset of at most 80 ms and total elapsed time within one second of nominal, including startup and shutdown. The 80 ms threshold is the plan's proposed criterion. These are development gates for this particular fixture.

During testing, the original short probe measured 55.875 ms peak absolute offset. An intermediate clock change exposed a refill stall. With bounded asynchronous decoding, a 100 ms output queue target and an output clock anchored to the sample count, the short check completed in 3.162 seconds, with all 75 frames, 74 paired samples and 36.875 ms peak absolute offset. A later rerun measured 3.167 seconds and a peak absolute offset of 32 ms with the same counts. The full 45,000-frame file was generated and hashed locally. Its real-time run is assigned to CI and remains unverified. Silent PCM tests device timing without testing perceived sound quality. The renderer probe excludes display scanout.

## Short playback checks on 2026-12-29

The isolated Linux runs for `0078d45` and `73bba5c` used the [CI dependencies](DEPENDENCIES.md), Xvfb,
software Vulkan and a PulseAudio null sink. The instrumented window probe started at 480 × 320
logical pixels. Normal launches retain the saved window size. The timing probes requested a
200 ms audio buffer. See [the virtual device settings](TESTING.md#ci) for reproduction.

| Probe | Frames | Paired timestamps | Peak absolute offset | Elapsed |
|---|---:|---:|---:|---:|
| Standalone playback, earlier local run | 75/75 | 74 | 14.875 ms | 3.048 s |
| Window, `0078d45` | 75/75 | 74 | 7.25 ms | 2.982 s |
| Window, `73bba5c` | 75/75 | 74 | 18.25 ms | 3.018 s |

For `0078d45`, elapsed time is the timestamp of the last submitted frame in the window probe.
The separate transition probe reached a peak offset of 38 ms across its rate and track changes.
The lifecycle probe completed 1,000 cycles with four descriptors and one thread at the warmed
baseline. Simulated 24, 30 and 60 fps and variable-rate clocks each reached two hours with zero
timestamp error. These simulations do not measure real-time device drift.

The window probe recorded 12,097,536 tracked device bytes after warm-up and at peak.
After closing, it reported zero bytes and zero blocks. Earlier attempts using the default window
size under CPU load missed frames. The shorter run covers three seconds of synthetic video.
[Long-run timing and memory acceptance](PLAYBACK_ACCEPTANCE.md) remains open.

## Linux window and clock measurements

Run these commands after building tools/benchmark.gpr. The generators refuse to replace an existing file. Reuse verified inputs on reruns. See tests/fixtures/MANIFEST.md for hashes.

    tools/bin/track_fixture
    tools/bin/transition_probe
    tools/bin/window_probe --short > obj/window.csv
    tools/bin/window_probe > obj/soak-window.csv

The window probe needs the corresponding short or sustained AVI above. It drives the normal window, transport, controller and device. A row records elapsed time, wall time inside the CPU submission call, video and audio positions in nanoseconds and Guikit device bytes. Each row describes a successful submission. Compositor and scanout latency are outside the measurement. The memory counter excludes driver overhead.

### Earlier development runs

Initially only 72 of 75 frames reached the window. Reducing the controller interval from 8 to 4 ms and skipping repaints for metrics alone improved delivery. An instrumented run still missed the 40 ms frame when the first two updates were close together. The controller now signals the window on frame or transport changes. The GUI waits at most 8 ms during playback to service input. Paused windows wait for native events for up to 60 ms and the controller sleeps until work arrives.

Three release runs with the signal delivered 75 of 75 timestamps and 74 paired samples each. Peak absolute offsets were 30.625, 33.625 and 32.25 ms. Each reached 33,684,480 bytes during the first 25 frames, stayed at or below that peak and released every tracked allocation when closing. A paused fullscreen sample used 0.4% of one CPU over five seconds. The short runs do not establish a 30-minute plateau.

The transition probe switches from 8 kHz Danish to 16 kHz English, samples ten advancing video positions per configuration and checks the German and Hebrew caption on both sides of 2 seconds. It repeats after stepping, seeking and changing speed. Eight sampled peaks in ms were 29.375 and 31.375 at normal speed followed by 42.25, 23.890625, 58.0625, 10.546875, 50 and 27 at 0.5×, 0.75×, 1×, 1.25×, 1.5× and 2×. An earlier host run reached 60.25 ms. The isolated null sink reached 72.625 ms. All were below the 80 ms limit. The corresponding eight seek requests appeared in a pending or completed controller snapshot within 2.14 ms. This includes polling at 2 ms intervals and excludes display latency.

The expanded transition probe sampled the same fixture after the read-ahead and audio scheduling changes. The measured peaks at 0.25×, 0.5×, 0.75×, 1×, 1.25×, 1.5×, 2× and 4× were 18.734375, 37.25, 19.703125, 34.25, 30.859375, 22.125, 27.25 and 47 ms. With +150 ms, −150 ms and zero manual audio delay at 1×, peak residual errors were 56.1875, 26.6875 and 34.375 ms. The comparison uses the requested media-time offset. Each configuration sampled ten moving positions. The silent fixture tests clock behavior. It cannot verify perceptual balance or pitch.

Three subsequent repetitions of the expanded probe passed. At 4× their peaks were 33.5, 54.25 and 22.75 ms. Across all configurations the largest was 74.9375 ms at 1.5×. This short test does not measure sustained drift.

A separate device run switched from USB through a missing device to HDMI, sought to 400 ms, selected 1.25×, paused, resumed and returned to USB. Peak absolute offset was 17.875 ms. Stop cleared playback and a restart reached 2.96 s of video and 3 s of audio. The tests use silent samples. They establish stream and clock behavior only.

## Digital output continuity

The Matroska PCM track ends before the video. A private PipeWire monitor originally received 18,944 correct samples, a gap of about 203 ms, then the remaining 256 samples. The video end triggered the final drain. Videolib now drains when audio decoding has ended and at most 25 ms of submitted samples remain, or when video has ended and all audio is queued. A failed drain reports an I/O failure. Five consecutive monitor captures matched all 19,200 signed samples in sequence, including the last 128 stereo frames. The check measures digital delivery and cannot assess a speaker or human perception.

After this correction the short engine run lasted 3.168 s with 75 frames, zero missed publications, 74 paired timestamps and 30.5 ms peak absolute offset. Three further window runs delivered every timestamp with peak absolute offsets of 32.25, 32.625 and 31.875 ms. All released the tracked device allocations.

## Repeated 1080p playback under load

While compilation jobs were active, two one-second MJPEG runs missed one and two frame publications. Their longest observed render calls took 50.94 and 57.01 ms. After the parallel rebuild finished, three successive runs of the same command delivered 30 of 30 frames with zero missed publications. They took 1.078, 1.074 and 1.071 seconds including startup and shutdown. Maximum conversion times were 9.09, 9.10 and 9.52 ms respectively. The normal-load sample supports the short 1080p30 result. CPU contention can prevent timely delivery.
