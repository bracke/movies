# Native installation review

**Pending for 0.1.0-dev.** Linux package generation, extraction and smoke tests are recorded in
[the release report](RELEASE_REPORT.md). The following installer lifecycle checks still need reviewed results.

| Target | Installer tested by CI | Review status |
|---|---|---|
| Linux x86-64 | DEB | Pending |
| Windows x86-64 | Setup EXE | Pending |
| macOS Intel | DMG | Pending |
| macOS Apple Silicon | DMG | Pending |

For `0078d45`, [portable checks](https://github.com/bracke/movies/actions/runs/52589863835)
passed on all four targets. The [native workflow](https://github.com/bracke/movies/actions/runs/52589880779)
runs installer checks after the corresponding builds succeed. The table tracks review of the
installation, playback, removal and file-preservation evidence separately from portable checks.

## Collecting evidence

The [native workflow](../.github/workflows/verify.yml) runs installation after successful builds on
main pushes, version tags and manual dispatch. Pull requests skip installation. Each disposable
GitHub-hosted runner verifies the downloaded package manifest and stages the exact uploaded installer.
Keep installation testing on disposable runners. The test installs and removes software.

For each target, record the commit, build inputs, OS and architecture, workflow URL, installer filename,
SHA-256, installed version, test log and any skips or failures. Check the following plan requirements.

- **M18-A1** requires clean installation, startup, opening local media and removal. Verify the installed
  catalogue and platform resources. On Linux check the desktop entry, icon and AppStream metadata
  before and after removal.
- **M18-A2** requires visible video and audible sound. Retain the Vulkan and audio probe results
  and record physical playback separately. A virtual output alone cannot establish audibility.
- **M18-A5** requires preservation of the input file and user state. Check the media digest and the
  settings sentinel seeded before installation. Verify that removal leaves both intact.

Use the [review format](TESTING.md#review-records) only after checking the evidence.
The release checker expects one record each for `Linux`, `Windows` and `macOS`.
Include both Mac architectures in the macOS evidence. Keep package formats outside this matrix
separate from installer results, including the AppImage, RPM and portable archives.
