# Reel

[Deutsch](README.de.md) · [Releases](https://github.com/1kom/Reel/releases) · [Report an issue](https://github.com/1kom/Reel/issues)

Reel is a native SwiftUI app for creating MP4 and M4V files on Apple Silicon. Move compatible video and audio tracks from MKV into MP4 without re-encoding, or choose exactly which tracks to convert.

**0.1.0 beta** · macOS 27 · Apple Silicon · English and German · [GPL-3.0-only](LICENSE)

![Reel export panel with video, surround audio and selectable subtitles](docs/export-en.png)

## Install

1. Install [Homebrew](https://brew.sh/) and run `brew install ffmpeg-full`. Reel uses the installed ffmpeg, ffprobe and ffplay executables.
2. Download the Apple Silicon ZIP from [Releases](https://github.com/1kom/Reel/releases), extract it and move Reel.app to Applications.
3. Launch Reel and choose EN or DE in the sidebar. The beta is ad hoc signed and has not been notarized. If macOS blocks the downloaded app, you can build it locally.

## Copy an MKV to MP4

1. Drop a video into Reel or press ⌘O.
2. Choose **Presets → Copy**, then select the tracks to keep. Individual audio track settings override the global setting.
3. For selectable text subtitles, check the subtitle track and select **Mux**. MP4 stores them as mov_text. Bitmap subtitles require **Burn** and video encoding.
4. Choose the output folder and click **Export**. Use the magnifying glass in Queue to reveal the result in Finder. Reel creates a separate file and adds a number if the name already exists.

Copy can fail if the selected codecs are incompatible with MP4. **Auto** may re-encode. Player support varies by device.

## Other workflows

- Encode H.264 or HEVC with Apple VideoToolbox or software encoders. H.264 ×2 uses two passes. Re-encoding uses 8-bit YUV420. Prefer Copy for HDR.
- Add external audio or subtitles. Create stereo AAC and 5.1 AC3 from the same surround track. Preview the first 15 seconds.
- Extract tracks, trim at keyframes, split by approximate size, join matching files or change the pixel aspect ratio.
- Save track rules and settings as presets. Batch jobs use the current rules. Watch mode checks new files every five seconds. A paused download can look complete, so move finished files into the watched folder and use a separate output directory.
- Edit metadata and choose local JPEG or PNG artwork. Optional searches send the search term to Apple's iTunes service. Video processing runs locally.

Keep Reel open until the queue finishes. Jobs do not persist across restarts. Logs and temporary files may contain local paths. Remove personal data before posting an issue.

## Build from source

Use the macOS 27 SDK and Apple Command Line Tools (`xcode-select --install` if missing). Start in a dedicated parent directory. The script updates **../Reel.app** and **../Reel.zip**.

```sh
brew install ffmpeg-full
git clone https://github.com/1kom/Reel.git
cd Reel
./build.command
```

For the beta source, check out `v0.1.0-beta` before building. See [release notes](CHANGELOG.md) for limitations.

## Credits and license

Thanks to [EmmGunn Software](https://emmgunn.com/wp/mp4tools-home/) for MP4tools and its published workflows. Reel is an independent project. [FFmpeg](https://ffmpeg.org/) is installed separately.

Copyright © 2026 1kom. Licensed under the [GNU General Public License, version 3 only](LICENSE). See [NOTICE.md](NOTICE.md) for attribution and source information.
