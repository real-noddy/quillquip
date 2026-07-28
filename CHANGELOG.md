# Changelog

All notable changes to QuillQuip are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Planned
- Richer tooltip options and refinement controls
- Broader app compatibility for text replacement
- Optional packaging / smoother backend startup with the app

## [0.1.0] - 2026-07-28

First public GitHub snapshot of the working local stack.

### Added
- macOS menu bar app with Accessibility-based text selection detection
- Contextual tooltip with **Refine**, **Rephrase**, **Shorten**, and **Extend**
- Local FastAPI backend (`127.0.0.1:8000`) using Hugging Face Transformers
- Default model: **Qwen/Qwen2.5-3B-Instruct**
- RAM-aware fallback to **Qwen/Qwen2.5-1.5B-Instruct** when system RAM is under 16GB
- Selection-scoped text replacement with paste / clipboard fallback
- Health endpoint and OpenAPI docs at `/health` and `/docs`
- Setup and run scripts: `scripts/setup.sh`, `scripts/run_backend.sh`
- User-facing docs: README, User Guide, Troubleshooting, Deployment notes

### Changed
- Replaced earlier DialoGPT / GPT-OSS 20B placeholders with Qwen2.5 Instruct defaults
- Disabled bitsandbytes 4-bit by default on Mac (CUDA-oriented); MPS used when available
- Documented the project as source-built (no App Store / official DMG yet)

### Known limitations
- Backend must be started manually
- Tooltip UX and options still need refinement
- Accessibility replacement quality varies by host app
- Packaging / notarization scripts are experimental

## Credits

- [Qwen2.5](https://huggingface.co/Qwen) instruct models
- Apple Accessibility APIs
- FastAPI and Hugging Face Transformers

Repository: [github.com/real-noddy/quillquip](https://github.com/real-noddy/quillquip)
