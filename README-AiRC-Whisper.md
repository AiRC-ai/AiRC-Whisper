# AiRC Whisper

AiRC Whisper is a polished macOS desktop app built on top of `whisper.cpp` for fast, offline transcription on Apple Silicon.

It is designed for simple handoff use on M-series Macs:

- native macOS media conversion via `AVFoundation`
- Apple Silicon `Metal` acceleration by default
- bundled `base.en` model plus on-demand model downloads
- drag-and-drop input
- progress, stats, transcript preview, and live logs in one window

## Screenshots

![AiRC Whisper overview](docs/screenshots/airc-whisper-overview.png)

![AiRC Whisper results](docs/screenshots/airc-whisper-results.png)

## Open Source and Branding

The code in this fork remains based on MIT-licensed upstream projects:

- `whisper.cpp` — see `LICENSE`
- OpenAI Whisper — see `THIRD_PARTY_NOTICES.md`

The AiRC brand is not open-licensed:

- `AiRC`
- `AiRC Whisper`
- `AiRC.ai`
- logos, icons, screenshots containing protected branding, and related trade dress

See `TRADEMARKS.md` for the branding/trademark boundary.

Private branding assets remain outside the public-source grant:

- the exact AiRC logo asset is expected in the ignored path `.airc_whisper_build/AiRCWhisper-source.png`
- if that private asset is absent, the rebuild still works, but the app will use the default macOS app icon instead of the branded one

## Public Repo Notes

This fork is prepared for public source hosting with the following constraints:

- generated `.app` bundles and zip artifacts are ignored
- local build/test folders are ignored
- source files no longer contain local absolute paths
- media conversion uses native `AVFoundation` instead of bundled `ffmpeg`

## Main Source Files

- `.whisper_easy_app_build/main.swift` — AppKit desktop UI
- `.whisper_easy_app_build/media_convert.swift` — native macOS media conversion helper
- `rebuild_airc_whisper.sh` — Apple Silicon app rebuild/package script
- `whisper_easy_run.sh` — single-file bootstrap script for local installs

## Build the App

```bash
./rebuild_airc_whisper.sh
```

That produces:

- `AiRC Whisper.app`
- `AiRC-Whisper-macOS-arm64.zip`
