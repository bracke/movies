# Release report for 0.1.0-dev

Release status is blocked. No platform is advertised as validated. Evidence is local to the Linux development checkouts on 2026-12-29. Pending changes in Guikit, Videolib, Hostkit and Audiolib are required.

The measurements below predate the code-review fixes. The updated checker requires matching input and output digests. Earlier milestone reviews are historical until renewed against a specific build.

* Nineteen AUnit groups passed. The application-only gcov measurement including live probes reported 4,091 of 4,527 lines, 90.36% in the recorded run. The release checker recomputes coverage from obj/coverage.txt. This is line coverage, with no branch coverage claim.
* Four simulated two-hour playback runs passed with zero timestamp error over 1,000,804 frames. The short synthetic run observed all 75 frames, 74 paired timestamps and a peak absolute offset of 31.75 ms. The PCM fixture ends before the last video frame. See BENCHMARKS.md for timing limitations.
* The Linux Xwayland run used its own temporary authenticated display on Wayland, a Vulkan presentation and framebuffer readback in windowed, fullscreen and restored modes, plus the PCM audio fixture. Automated sound output and control probes passed. Normal playback from the extracted package delivered all 19,200 expected samples to the isolated monitor. No listener evaluation was performed.
* Focused tests passed in Videolib (98 total including 15 seeking and thumbnail tests, 44 foundation, 12 source and subtitle robustness, ten rendering, thirteen styled subtitle and four player tests) and Audiolib (four playback tests). Guikit passed 205 tests. Hostkit passed 191 with five skips. These results have different scopes.
* The Linux lifecycle probe checked exact timestamps over 1,000 cycles. File descriptor and thread counts returned to the warmed baseline every 50 cycles.
* GNATprove reported 27 discharged checks for Movies.Timeline. The public GNATdoc output is generated under obj/api. Giflib emits upstream interface warnings during builds.
* The live transition probe covered eight rates, ±150 ms manual delay and switching audio parameters. Windows and macOS named output paths have only been compiler checked. On Linux the settings and inspector controls were exercised at 150% with Danish labels.
* Local Ada Quality assessment 1 completed all 14 commands. It flagged eight indicators including complexity, exception handling, documentation, naming, release metadata, development pins and coverage import. Follow-up work includes a coverage inventory, documented interfaces, review of all 18 exception handlers, manifest metadata and a separate audio probe. The central policy flags local development pins and decision complexity. No quality waiver was applied. Improve project discovery and Quality Manager dry-run configuration were exercised.
* The staged Linux executable passed the CLI, headless and live checks. The extracted Debian launcher passed version, headless GUI and live Vulkan/audio checks. A development Debian package is built with dpkg-deb. System installation and removal have not been tested. The combined Debian and RPM route lacks nfpm. Windows and macOS native runs are outstanding.

See TASK_STATUS.md for the open acceptance matrix. See BENCHMARKS.md for frame cost. The release checker lists all 101 plan criteria individually and requires separate reviewed records for Linux, Windows, macOS and sustained playback. The machine-readable development report hashes the local files available at report time. It does not attest to a clean source revision or a release candidate.

91 individual criteria have local evidence in [MILESTONE_ACCEPTANCE.md](MILESTONE_ACCEPTANCE.md). Ten criteria remain open. M7-A3 and M17-A2–A3 require sustained timing and memory measurements. M18-A1, A2 and A5 require native installation, playback and removal checks. M19-A1 and A4–A6 require the remaining evidence, listening and release review.

Sustained playback evidence is pending.
Platform install evidence is pending.
Milestone sign-off is pending.
