# NeuTTS Voice 0.1.1 build 2

VoiceOver / Spoken Content voice app for Charlie. Original harness; engine runtime is upstream open source, linked at build time in CI. **Ship-empty: no model weights, voices or tokens are bundled** (workflow guard fails if a model file enters the IPA). Model downloads in-app into the shared App Group container, with spoken progress every 10 percent and loud errors.

## Licence
NeuTTS Mini 1: NeuTTS Open License 1.1 (not OSI; commercial use limited above the licence revenue threshold). Runtime code from neuphonic/neutts under same licence; parts Apache-2.0/BSD as upstream notices state. Weights are gated on Hugging Face: you accept Neuphonic terms and use your own read token. Nothing is bundled.

## Install (important)
Install as a real app with **iLoader** (preserves App Groups). Not LiveContainer (extension cannot register), not Sideloadly (strips App Group, extension cannot see model). Free Apple ID: this counts as one of 3 active apps; extension counts toward 10 App IDs / 7 days.

## Use
1. Open app, download model (accept Neuphonic terms on Hugging Face first, paste your own read token; token not stored).
2. Speak test in app.
3. Settings > Accessibility > VoiceOver > Speech > Voices > choose voice. Placeholder-only list = model missing/container missing/stale cache: check Diagnostics, restart device once.
4. Rate changes pitch too. Long text chunked at sentences, about 180 characters.

## Build
Create empty repo `NeuTTSVoice`, push this source (no workflow), upload `build.yml` whole to `.github/workflows/build.yml`, run workflow, send artefact zip back for bare IPA.
CI clones neuphonic/neutts, runs runtime/scripts/build_apple.sh, links local Swift package Vendor/neutts/runtime (product NeuTTS, C API neutts_*). CPU GGUF path; Neural Engine .mlmodelc files are not downloaded (122 MB extra, optional later).

## Limits
Not device-verified. First CI run may surface upstream API/package-name differences; read xcodebuild log artefact. Neural TTS latency/memory in VoiceOver extension (tight memory limit) is the real test: swipe-speed responsiveness, cancel behaviour, long reading. Japanese voice needs 107 MB dictionary, not downloaded; other 8 languages included. Voice cloning/encoder not included.
