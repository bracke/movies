# Release report for 0.1.0-dev

**Release blocked.** This report covers [Movies 0078d45](https://github.com/bracke/movies/commit/0078d45)
on 2026-12-29. No platform has release sign-off.

## Verified results

The Linux x86-64 run used an isolated workspace with the [CI revisions and patches](DEPENDENCIES.md).
The release checker matched these five measurements to build inputs
`9965683546584e5e4e81aa9f043d909181db785867e4037bc805f6429ef739bf`.

| Check | Result | Evidence in the verification workspace |
|---|---|---|
| Application line coverage | 5,534 of 6,140 lines, 90.13% against a 90% minimum | `obj/coverage.txt` |
| AUnit | 20 groups, zero failed assertions or unexpected errors | `alire/alr_test_local.log` |
| Timeline proof | 25 checks by provers, two by flow analysis | `obj/proof/gnatprove/gnatprove.out` and [scope](SPARK.md) |
| GNATdoc | Public API generated | `obj/api/index.html` |
| Fixtures | Full and suite inventories passed | [Fixture manifest](../tests/fixtures/MANIFEST.md) |

The validation build passed both headless smoke tests. The Linux Vulkan run passed single-track and
multitrack playback, track changes, rate and delay checks. The [short window run](BENCHMARKS.md#short-playback-checks-on-2026-12-29)
submitted all 75 frames with 74 paired timestamps and a 7.25 ms peak absolute offset.
The missing-display negative test returned its expected skip. The required live probes passed
on a virtual desktop. Physical audibility still needs review. The KWin checks restored two windows
and verified that a transfer into the first position selected the incoming tab.

[Portable CI](https://github.com/bracke/movies/actions/runs/52589863835) passed on Linux, Windows,
Intel macOS and Apple Silicon macOS. The [main push](https://github.com/bracke/movies/actions/runs/52589863819)
skipped sustained and tag-only checks. The [manual run](https://github.com/bracke/movies/actions/runs/52589880779)
started the sustained job. Native and sustained results were pending at the time of this review.
No release was published.

## Earlier package checks for `73bba5c`

Local Linux development packaging produced AppImage, DEB, RPM and tar.gz files. All four SHA-256
checks passed and each contained the validated AppStream metadata. The AppImage passed both smoke
checks in extraction mode. The workflow pins nFPM 2.49.2 for DEB and RPM generation.
The Windows outputs are a portable ZIP and setup EXE. Each Mac architecture has a DMG and tar.gz.
A tagged release requires ten packages and a combined SHA256SUMS file. Local release tests with
synthetic files rejected tag mismatches and missing, modified or extra packages.

## Open release gates

- [Playback](PLAYBACK_ACCEPTANCE.md) requires sustained timing and memory measurements.
- [Installation](INSTALL_ACCEPTANCE.md) requires reviewed results for Linux, Windows and both Mac architectures.
- [Milestones](MILESTONE_ACCEPTANCE.md) lists the ten criteria without historical results.
  The other 91 records need review against the current build. All 101 milestone gates remain blocked.
- Physical listening, distribution notice review, quality findings and release artifact review remain open.

Run `tools/bin/release_check` from the verified workspace to refresh `obj/release.tsv`.
[Testing](TESTING.md#review-records) explains how the checker matches review records to the build.

## Earlier development evidence

These measurements predate the current snapshot. Their hardware, fixtures and test scope differ.

* Four simulated two-hour playback runs passed with zero timestamp error over 1,000,804 frames. The short synthetic run observed all 75 frames, 74 paired timestamps and a peak absolute offset of 31.75 ms. The PCM fixture ends before the last video frame. See BENCHMARKS.md for timing limitations.
* The Linux Xwayland run used its own temporary authenticated display on Wayland, a Vulkan presentation and framebuffer readback in windowed, fullscreen and restored modes, plus the PCM audio fixture. Automated sound output and control probes passed. Normal playback from the extracted package delivered all 19,200 expected samples to the isolated monitor. No listener evaluation was performed.
* Focused tests passed in Videolib (98 total including 15 seeking and thumbnail tests, 44 foundation, 12 source and subtitle robustness, ten rendering, thirteen styled subtitle and four player tests) and Audiolib (four playback tests). Guikit passed 205 tests. Hostkit passed 191 with five skips. These results have different scopes.
* The Linux lifecycle probe checked exact timestamps over 1,000 cycles. File descriptor and thread counts returned to the warmed baseline every 50 cycles.
* GNATprove reported 27 discharged checks for Movies.Timeline. The public GNATdoc output is generated under obj/api. Giflib emits upstream interface warnings during builds.
* The live transition probe covered eight rates, ±150 ms manual delay and switching audio parameters. Windows and macOS named output paths have only been compiler checked. On Linux the settings and inspector controls were exercised at 150% with Danish labels.
* Local Ada Quality assessment 1 completed all 14 commands. It flagged eight indicators including complexity, exception handling, documentation, naming, release metadata, development pins and coverage import. Follow-up work includes a coverage inventory, documented interfaces, review of all 18 exception handlers, manifest metadata and a separate audio probe. The central policy flags local development pins and decision complexity. No quality waiver was applied. Improve project discovery and Quality Manager dry-run configuration were exercised.
* The staged Linux executable passed the CLI, headless and live checks. The extracted Debian launcher passed version, headless GUI and live Vulkan/audio checks. A development Debian package is built with dpkg-deb. System installation and removal have not been tested. The initial Debian-only test used a different packaging path from the current nFPM workflow.
