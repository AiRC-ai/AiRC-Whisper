# Security Policy

## Supported Code

Security fixes are made against the current `main` branch. Generated app bundles and ZIP files in local builds are development artifacts; they are not Developer ID signed or notarized releases.

## Reporting a Vulnerability

Please use GitHub's private vulnerability-reporting flow from this repository's **Security** tab when it is available. Include:

- the affected commit or version
- the macOS version and hardware architecture
- concise reproduction steps
- the expected and observed security impact

Do not put exploit details, credentials, private media, or personal transcripts in a public issue. If GitHub does not offer a private reporting form, contact the repository owner through the public profile to establish a private channel before sharing sensitive details.

## Dependency Reports

AiRC Whisper vendors `whisper.cpp` and `ggml`. Reports that affect the AiRC app, packaging, model handling, or runtime integration belong here. Issues that affect only the upstream engine should also be reported to the relevant upstream project.

The bundled `base.en` model is downloaded from a pinned upstream revision and verified against its published SHA-256 during a clean build.
