# Dependency audit

The current build uses 25 public revisions in [ci/siblings.lock](../ci/siblings.lock)
and three repository patches. Earlier Linux checks for Movies `0078d45` and `73bba5c` used
Textrender `b41fb5e`. Use the lock file at each commit for the complete
dependency list. Books and Files are design references. The table lists selected CI revisions
and the reference checkouts observed on 2026-12-29.

The application, tests and tools pin GNAT Native 15.2.1. Apple Silicon CI selects GNAT Native
15.3.1 and updates exact 15.2.1 pins in temporary manifests before resolving dependencies.
Movies enables Ada 2022, assertions, overflow checks, strict warnings and the 120-column rule.
Videolib defaults to its validation/static build with AVC enabled. See its codec review before distribution.

The Hostkit revision below includes `Hostkit.Fs.Move_Exclusive` and named playback devices. Hostkit enumerates up to 64 PulseAudio sink IDs with libpulse and requires a match for a named output before opening it. Windows uses waveOut interface identifiers and macOS uses Core Audio device identifiers. Both new native selectors still require runtime testing. Default output retains the previous API behavior.

| Checkout | Revision | Role |
|---|---|---|
| books | 6caaad13a0c52b8554fec9e4e8e995d5ee584ea7 | Reference for application, storage and packaging conventions |
| files | 5ddf9caa669a72b9819e82b75c22189ce757214e | Reference for GUI conventions |
| guikit | 9887e974844cbfebdf350a683b281b2bb0dde7ea | Image quads, Vulkan submissions, fonts, accessibility |
| hostkit | 9ab03bc5bef2826b9288a91197b1223d5266a7e8 | File guards, revisions, locks, durability and host services |
| videolib | 822a641ac19316d1898e421694877b89f0c8c5b1 | Readers, Players, Playback, Thumbnails, Rendering and Subtitles |
| audiolib | 77261902f9bd5ae6b03a37e2742ee098917b7fe1 | Videolib's integrated audio dependency |
| project_tools | e2e873676fca4be4dcd9b847a91af4e15c6ab2e7 | Source checks, test registry and coverage |
| a11ykit | ffcd8eb57f06dc948b91613fb071cb83dd949f05 | a11y |
| cryptolib | b37c4c1426e9c5726b75984ff495727e96bab895 | Transitive dependency |
| giflib | 5e32483138acb54cfe2c1e54c01e698ef38d8ff3 | GIF |
| humanize | 60c99ebd3d4080e92b8455fba47adc9c50f19fc3 | Transitive dependency |
| i18n | 220d6e5d8a1268fa3321baf5f0202a645b432086 | Localization |
| imagelib | b327a26d4fe10f7bb74295f3708f525a6e5b5c49 | RGBA and PNG |
| jpeglib | e66fcfc309d47e63cf882f4d2f4b338e8e54d6dd | JPEG |
| jsonlib | 24a1b18a7be19bb65725d8114c4f069658ced614 | History |
| messages | f668ce19fbd4a1264130585d5c9f340343d5f656 | Catalogue runtime |
| shaping | 400097f2577878594de765406a394c0701a8ffec | Text layout |
| textrender | c9b7cc165e5dfb0522cd8afe59c3c03d34c7ac68 | Text rasterization |
| tomllib | e79115f9a823e14435e8bee077cec7fa68f5c1be | Preferences |
| zlib | 46fb5585bfbdadaaf160a0ca68938e01b285f126 | Compression |

Other resolved packages include df_vulkan 0.1.0, openglada and openglada_glfw 0.9.0, system libglfw3 3.3.10 and libx11 1.8.7. AUnit 26.0.0 is confined to the tests. The Linux executable links the system Vulkan loader and GLFW. No external media decoder appears in the application closure.

Books, Files and Guikit use MIT OR Apache-2.0 WITH LLVM-exception. Videolib, Audiolib, Hostkit and project_tools declare MIT. Movies declares MIT OR Apache-2.0 WITH LLVM-exception. Distribution notices and native package contents still need review.

## Hosted CI

The [preparation action](../.github/actions/prepare/action.yml) fetches each locked commit into a
fresh sibling directory. It applies [Guikit](../ci/guikit.patch), [Audiolib](../ci/audiolib.patch)
and [Videolib](../ci/videolib.patch) changes to those copies. Hostkit includes its required changes
in the pinned commit. The raw Unicode, CLDR and time zone cache is shared across systems.
Generated i18n data is cached per OS, architecture, upstream input hash and i18n revision.

### Local checkout differences

On 2026-12-29 the following local HEADs differed from the CI lock. Uncommitted edits can also
change the build. The evidence checker hashes source inputs before and after each measurement.

| Checkout | Local HEAD | CI commit |
|---|---|---|
| cryptolib | `cce3c24dd3e338008980a5f8b7536d454eb57cc5` | `b37c4c1426e9c5726b75984ff495727e96bab895` |
| httpclient | `f18937757194b441d92f50cdd2e4c609b57c0741` | `0d453b63b55467fe3de42269fadbb8e3e6354d1c` |
| regexp | `da252cface76b32991eb4bb7f0f8c82aa65192e6` | `1925917d84e16a7a8890df8a1668b45c69a2ac55` |
| zlib | `7c5679f7641097ad6de7df362a1a9ebb44d32994` | `46fb5585bfbdadaaf160a0ca68938e01b285f126` |

## Required integration changes

Apply each patch once against its matching base in a disposable workspace. Existing local checkouts
may already contain these changes.

Movies requests Textrender's Enhanced mode with automatic hinting and grayscale coverage.
The Guikit patch includes the text changes from [128bb82](https://github.com/bracke/guikit/commit/128bb82).
These expose rendering options and correct glyph dimensions when positioning text on pixel boundaries.

* Guikit adds a dynamic image quad and independent texture, a shared byte fill callback, bulk staging copy, storage identity checks and a slider role mapped to A11y.Roles.Slider. One dynamic image can be submitted alongside static atlas images. Dynamic limits are 8,192 pixels per dimension and 32 MiB.
* Audiolib exposes output gain, stereo balance, device selection, pitch-preserving stretch and variable-pitch resampling at 0.25–4×.
* Videolib adds acknowledged player controls, initial seek and gain before output, and a frame with its matching serial. It also exposes initial audio selection, the selected audio track and heard position, direct rendering into caller storage, parallel row conversion, text preferences, a subtitle clock override, track-specific thumbnail extraction with cancellation and synchronized frame and memory counters. It also reports decoder channels and positions, queue depth and configuration-record profiles. A session can adjust audio delay and tune read-ahead within the user limit. Legacy asynchronous controls are still available to existing applications.

## Outstanding upstream contracts

* Videolib.Thumbnails.Extract_File accepts an optional Video track ID. Both memory and file thumbnail readers receive the request cancellation token at open time. The 15 M9 seeking and thumbnail tests passed, with application tests for track selection and unavailable IDs.
* Videolib now uses Hostkit directly for its optional Regular_Only policy. The opened descriptor is transferred into Stream_IO. Movies enables this for video and subtitle reads. Separate opens can still observe different regular files. Retaining one source across inspection, preview and navigation and supporting end-to-end cancellation remain open.
* Videolib accepts a copy of each adjustment before executing host operations. The caller waits up to five seconds for acknowledgement. The output watchdog reported Timed_Out during the private server suspension in TESTING.md. Drain failures propagate and stopping flushes queued samples. Physical hotplug remains untested. Videolib retains its last-resort task abort during shutdown. Movies issues none.
* Guikit passed eight Linux resize and rotation cycles with sampled pixel comparisons. BENCHMARKS.md records the device allocation high water mark. Repeat on native Windows and macOS.
* A11ykit owns the AT-SPI relation set signature and Surface projection. Orca reported a relation signature mismatch and an unknown Surface interface during the Linux run. Repeat the focus and activation test in TESTING.md after upstream fixes. Confirm timing on inter-frame sources with multiple language tracks before claiming sync across every transition.

## Linux package closure

The builder disables automatic project search paths and overrides the toolchain LD_RUN_PATH with /usr/lib. The staging command strips debug sections from its own copy, checks the dynamic section with readelf and rejects unexpected staged files. dpkg-shlibdeps supplies the ELF dependencies. PulseAudio is loaded at runtime, and fonts-dejavu-core supplies the default font. The package declares both. The development system reported diversion warnings for the merged /usr loader path and unused direct X11 links. The extracted launcher resolved all dependencies. The host NX EGL preload appears in ldd only on this machine and is absent from the ELF dependencies. No sibling checkout is needed to resolve a library at runtime.

Windows staging uses MSYS2 ldd on the original executable, resolves drive paths and copies non-system runtime DLLs alongside movies.exe. It leaves the system Vulkan loader to the driver. The shared macOS packager handles frameworks, MoltenVK and bundle signing. Both native payloads still require native verification and redistribution review.
