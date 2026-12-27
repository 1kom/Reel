# Reel v0.1.0-beta

First public beta for Apple Silicon Macs running macOS 27. Requires Homebrew and `brew install ffmpeg-full`.

- Copy compatible video and audio into MP4 or M4V, or encode H.264 and HEVC.
- Select multiple audio outputs, add subtitles and extract tracks.
- Trim, split, join and edit metadata.
- Save presets, queue batches and watch folders in English or German.

## Before trying the beta

Use copies of important media. This build is ad hoc signed and has not been notarized. Preview is limited to 15 seconds. Cuts follow keyframes and split sizes are approximate. Re-encoding is 8-bit. Keep the app open until all jobs finish.

The source archive includes the build script and GPL v3 license. Verify the downloaded archives with `shasum -a 256 -c SHA256SUMS` in a folder containing both ZIPs and the checksum file.
