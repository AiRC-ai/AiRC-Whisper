# AiRC Whisper

AiRC Whisper is a macOS desktop app for fast, offline transcription on Apple Silicon.

This repository is the AiRC Whisper app project. It uses the `whisper.cpp` runtime and OpenAI Whisper model family under the hood, but the repo front door is the AiRC app, not the upstream engine project.

## Screenshots

![AiRC Whisper overview](docs/screenshots/airc-whisper-overview.png)

![AiRC Whisper results](docs/screenshots/airc-whisper-results.png)

## What It Does

- offline transcription on macOS with a simple desktop UI
- Apple Silicon Metal acceleration by default
- native media conversion through `AVFoundation`
- drag and drop input
- model selection with bundled `base.en` and on-demand downloads
- progress, stats, logs, and transcript preview in one window
- export to `.txt`, `.srt`, `.vtt`, and `.json`

## Build The App

```bash
./rebuild_airc_whisper.sh
```

That rebuild script produces:

- `AiRC Whisper.app`
- `AiRC-Whisper-macOS-arm64.zip`

## Quick Local Run

If you want the simpler shell-based runner instead of the desktop app:

```bash
./whisper_easy_run.sh /path/to/input.mp4
```

That script bootstraps the local environment, downloads the selected model if needed, converts the media, and writes transcript exports next to the source file by default.

## Repo Layout

- `.whisper_easy_app_build/main.swift`
  AppKit UI for the macOS app
- `.whisper_easy_app_build/media_convert.swift`
  native macOS media conversion helper
- `rebuild_airc_whisper.sh`
  rebuilds and packages the Apple Silicon app bundle
- `whisper_easy_run.sh`
  all-in-one shell runner for local installs
- `docs/screenshots/`
  branded app screenshots used in the README
- `scripts/render_airc_readme_assets.swift`
  helper used to render README screenshot assets

## Open Source Foundation

This repo includes source built on top of MIT-licensed upstream projects:

- `whisper.cpp`
- OpenAI Whisper

See:

- [LICENSE](LICENSE)
- [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## Branding Boundary

The source code is public. The AiRC brand is not.

No trademark or branding license is granted for:

- `AiRC`
- `AiRC Whisper`
- `AiRC.ai`
- logos, wordmarks, icons, branded screenshots, and trade dress

See [TRADEMARKS.md](TRADEMARKS.md) for the exact boundary.

## Private Logo Asset

The exact branded app icon is expected in the ignored local path:

```text
.airc_whisper_build/AiRCWhisper-source.png
```

If that private asset is not present, the rebuild still works, but the app falls back to the default macOS app icon instead of the branded one.

## Notes For This Fork

- generated `.app` bundles and `.zip` files are intentionally ignored
- local verification folders are intentionally ignored
- hardcoded local absolute paths were removed from the public source
- the app now uses native `AVFoundation` conversion instead of bundled `ffmpeg`

## Upstream Engine

This project still vendors the `whisper.cpp` engine source because the app depends on it. If you need the original engine project history or upstream docs, use the `upstream` remote in this repo.
