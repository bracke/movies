# Working on Movies

Use movies_implementation_plan.md as the specification and docs/TASK_STATUS.md as the execution record.
Keep executable code in Ada 2022, preserve runtime checks, and keep source lines within 120 characters.
Use Videolib for playback, Imagelib for PNG, Guikit for rendering and Hostkit for native operations.
Do not change sibling sources without owner approval. Do not fetch media or overwrite input files.
Add English, Danish and German catalogue entries for UI text. Follow docs/TESTING.md for regression checks.
Record skips separately from passes. Keep release status blocked until all mandatory evidence is present.

## Shared libraries

Always merge approved shared-library changes into the owning repository's default branch
as part of the same task. Fetch upstream first, preserve unrelated work, run the relevant
checks, push the integration and verify the remote branch contains the commit. Update
consumer pins immediately and remove superseded patches. Never leave shared changes
only in a working tree or carry them as application patches. If permissions or branch
protection block the merge, report the exact blocker immediately.

## Ada automation

Use Ada 2022 for automation, including builds, tests, fixture generators,
benchmarks, release checks and CI helpers. Do not create, generate, restore
or run scripts. This includes temporary wrappers and inline interpreter
commands. Use the existing compiled tools and pass arguments directly.
If a tool is missing, implement it in Ada and document how to build and
test it. Keep test inputs as data and use compiled helpers for executable
fixtures.
