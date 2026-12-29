# Local media boundaries

Treat file names, file contents, subtitles, drag data and saved state as untrusted. Movies checks paths before opening regular files with Hostkit, rejects URL and network-share syntax, and uses no shell, external playback process or network resolver. A mounted filesystem can still be remote. Every Videolib file open in Movies uses the regular-file policy. Hostkit refuses final symbolic links and special files. Videolib reads through the checked descriptor. Each separate open still resolves the path again. Revision checks detect changes during preparation and before playback and previews, but cannot exclude all races with a different regular file or a changed parent directory. Avoid opening files in directories controlled by another user.

The media limits and cue boundaries group creates its own temporary directory. It exercises truncated raw frames, invalid dimensions, unsupported chroma, incomplete GIF and RIFF headers, oversized cue text, reversed and excessive times, literal links and overlapping cues at their exact start and end times. The lifecycle probe samples Linux descriptor and thread counts during repeated open, seek and stop cycles.

Limits include eight open tabs, one recently closed tab, 1,000 queue entries per tab, 4,096 bytes per path, 128 chapter timestamps, 64 selectable tracks per A/V kind, 1 MiB metadata, 4 MiB subtitles, 8,388,608 frame pixels, a default three-frame lookahead that can grow to 32 at speed or with an audio lead and one pending thumbnail. Each preview is limited to 256 by 144. The 32-slot cache holds at most 4.5 MiB of pixel data. The independent preview session limits memory to 128 MiB, lookahead to one frame and seek scanning to 32 MiB or 2,048 packets. The Vulkan device memory budget is 128 MiB. The budget excludes CPU memory, driver overhead and other processes.

Opening a file never writes media. PNG export writes a new file in a private adjacent directory, mode 0600 where supported. A successful write, sync and close precede publication. All moves require native exclusive rename support. A conflict at an occupied name fails safely.

For an existing PNG, a fresh Replace click or unmodified F4 confirms its revision. Movies checks the active and queued inputs, rejects links and checks the PNG signature. It moves the confirmed entry aside, verifies the moved identity and metadata, then publishes exclusively. Rename can change the metadata change time, so that field is checked before moving and again for stability before cleanup. This sequence briefly leaves the destination absent. It cannot provide an atomic revision comparison or exclude concurrent writes through an already open handle.

If publication fails, Movies tries to restore the original without replacing any new arrival. After interruption or a failed restore, look beside the destination for `<filename>.movies-save-N/original.png` with N from 1 through 9. Check both files before choosing which to keep. A leftover `new.png` is an unfinished export.

History includes sensitive local paths only after opt-in. No file associations are registered by running the player. No embedded attachment is automatically opened.

Remaining review includes path races, cancellation inside blocking host calls, platform ACLs, device loss, malicious container corpora, exhaustion and crash recovery.
