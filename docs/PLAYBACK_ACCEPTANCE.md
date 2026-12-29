# Sustained playback review

**Pending for 0.1.0-dev.** The [short Linux measurements](BENCHMARKS.md#short-playback-checks-on-2026-12-29)
cover three seconds. The two-hour simulated clocks exercise scheduling. Sustained device timing,
memory stability and physical listening still need review.

For `0078d45`, the short window probe submitted all 75 frames, paired 74 timestamps and measured
7.25 ms peak absolute offset. Tracked device memory returned to zero after close. The
[manual verification run](https://github.com/bracke/movies/actions/runs/52589880779) includes a
separate job for the two real-time probes. Their results await review.

## Required measurements

Run [Verify Movies](https://github.com/bracke/movies/actions/workflows/verify.yml) by manual dispatch
to collect evidence before tagging. The sustained job also runs on version tags. It generates a
30-minute local AVI with silent PCM, verifies its digest and runs two separate real-time probes.
The job uploads available CSV files as `playback-timing` even after a failure.

| Evidence | Review |
|---|---|
| `obj/playback.csv` and playback log | Check every expected video timestamp and zero missed publications. |
| `obj/window.csv` and window log | Check all submitted frames, final timestamp, device bytes and cleanup. |
| Both runs | Require 45,000 frames at 25 fps, at least 44,999 audio pairs, peak absolute offset at most 80 ms and elapsed time within one second of 1,800 seconds. |
| Memory | Verify the peak stays at the first 25 frames’ warm-up peak and tracked allocations return to baseline after close. |
| Physical output | Record visible playback and an audible listening check with a local sound-bearing clip on each claimed platform. |

Record the commit, build input digest, fixture hash, platform, device, renderer, viewport, buffer,
run URL, artifact hashes and observed results. Review the limits in M7-A3 and M17-A2–A3.
The virtual sink cannot establish audible playback for M18-A2 or M19-A4.
Record failures and skips separately. For local commands see [Benchmarks](BENCHMARKS.md#interleaved-av-fixture).

After review, use the [evidence format](TESTING.md#review-records) with the ID `playback`.
The release checker requires the accepted version and exact build input digest.
