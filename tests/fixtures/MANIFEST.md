# Test inputs

Movies reads fixtures directly from the approved sibling checkout under ../videolib/tests/fixtures. It does not redistribute media. The upstream tests/fixtures/MANIFEST.md gives generator, license and expected content details for the generated set. Use the Videolib generate_fixtures and check_fixtures tools for that set. Preserve the upstream fixture directories for other test cases. The hash list below identifies the local inputs used for this run. Recheck upstream generation and licensing before redistributing any of them.

The variable frame rate test uses Videolib's shared Ada fixture builders in tests/src/shared to create a disposable Matroska stream in a temporary directory. It contains two synthetic 8 by 6 I420 video tracks with alternating 35 and 65 ms spacing and a third unsupported track. The builders are test-only dependencies.

The tests create disposable SRT, WebVTT, history and PNG files locally. The audio and live probes play the short PCM fixture. The benchmark uses a separate synthetic 1080p input. Hashes below are SHA-256 relative to the upstream fixture directory.

    212b690c5e6601262726325df4990819e47267d088fdaa8cdb22de6e101f9baa  coded/mpeg4_weighted.mp4
    17d3c1184a6a56e7fcaad4af49c68f4f9f89161287b27afea1e6cf7e503a3dc4  generated/y4m_gradient_444_16x16.y4m
    319fe2ee2437443ebd43a3411f77026949e5cfa9da1d938ae2041dd9a00fa041  generated/y4m_bars_420_32x24.y4m
    70a8be0650927f956924a1515de153fbf60ee8b32aaca38c4addf8396e92cdf3  generated/mkv_raw_laced_8x6.mkv
    c9842c979b6f7516660a26c7ac93e9e56c84ed5bd27150ee958ba438c5f7ee09  generated/avi_rgb24_bottomup_5x3.avi
    258d2dc8326ba0aa074d688ce5c8ab6537b9afe4e9b7602eb05d87ea73e56245  generated/mov_raw_rgb24_5x3.mov
    adaf12bdeaf2a79a6bb9dc20d3fa3339b0c4aa6f9c623fb7b814eaa908b6aaf2  generated/gif_disposal_12x8.gif
    e5d11188504de72bdd63417348703418e0f16b0dc8aedd3d54b877599d18caf4  generated/ivf_vp8_references_44x30.ivf
    d7c0edc1f044ac01f30b7a50ad6660e342f1330a9dd7f9fd7fcf2ba3eee2e9e9  generated/avi_mjpeg_audio_32x16.avi
    211c8dc19965cda246f31c5ff3f109f7dec242f9ed79b54704176b242c98a58e  coded/vp9_pq.webm
    8d04fbb7312de54f412677be1a7862c59110699fdf882d134bf9c353318aeea9  ffv1/ffv1_rgb_range_crc_16x16.mkv
    12249f633c791f7bd4b98180b13c96b6139cd2f0eb72c47bb60db0e42ab73894  interop/audio/mkv_raw_pcm_s16le.mkv
    ae06cd1a34a3e584545a244523d312e921c02141a0b82d1f68507d7f70c47784  benchmark/mjpeg_synthetic_1080p.avi

The seek pixel test uses the upstream MIT 16×16, 24 fps gradient fixture. The four expected SHA-256 values come directly from its planar 4:4:4 payloads at zero-based frame indices 0, 1, 6 and 7. Each payload starts at byte offset 40 + 774 × index and spans 768 bytes, excluding the Y4M frame header.

Movies-generated test data from tools/bench/track_fixture.adb contains four seconds of video with separate 8 and 16 kHz silent PCM tracks and two subtitle tracks. The live test uses the second audio and subtitle tracks.

    84e60709c0dd61bfea5d6de3295d4c6f95624958d5c58b0052d6a73cc82e88dc  obj/multitrack.mkv

Movies-generated test data from tools/bench/soak_fixture.adb, under the project license, contains synthetic grayscale frames and digital silence. The development build produced the following SHA-256 digests.

    a26225fe3245e1dd1ec798bf970244372ba291897ecd0d7944e278f4ea1642ac  obj/short.avi
    bec10503c94568b2f47dc2043338e9332117c0463ab378ac428a79acaf852494  obj/soak.avi
