## Third-Party Notices

This repository builds on upstream open-source projects. Keep their notices and license files intact when redistributing source or binaries.

### whisper.cpp

- Upstream: https://github.com/ggml-org/whisper.cpp
- License: MIT
- Local license file: `LICENSE`

### OpenAI Whisper

- Upstream: https://github.com/openai/whisper
- License: MIT

### Apple Frameworks

The macOS app uses Apple system frameworks such as `AppKit` and `AVFoundation` that ship with macOS. They are not redistributed as part of this repository's source code license grant.

## Packaging Note

The AiRC Whisper macOS app now uses native `AVFoundation` media conversion and no longer bundles `ffmpeg`, `libx264`, or `libx265`. That keeps the bundled app runtime aligned with the MIT-licensed Whisper stack plus Apple system frameworks.
