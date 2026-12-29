# Media support

Run `bin/movies --formats` for the build's container, codec and profile table. The checked-in [binding table](bindings.txt) is generated from Videolib.Capabilities. Rebuild and redirect that command to docs/bindings.txt when changing the engine. The checker compares the full output.

A row describes an engine capability. Actual tracks are subject to stream parameters, profile, encryption, timestamps and limits. A successful inspection alone does not establish playback. The tests exercise selected actual inputs listed in [the fixture manifest](../tests/fixtures/MANIFEST.md). The live Linux clip pairs Matroska video and PCM. Other table entries lack systematic end-to-end playback evidence.

Text support includes explicit local SRT and WebVTT and selection among supported embedded text tracks. Settings offers text font, size, color, background and timing adjustments. Embedded attachments and bitmap subtitles are outside this build. PNG screenshots omit captions by default. Enable caption capture in F2 to save the visible overlay. See the upstream Videolib codec review and validate redistributability before publishing packages.
