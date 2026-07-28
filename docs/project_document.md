# QuillQuip — project document

Current architecture and scope for contributors. Prefer the [README](../README.md) for day-to-day setup.

## Summary

QuillQuip is a privacy-first macOS writing assistant: select text anywhere, rewrite it locally with Qwen2.5 Instruct, replace the selection. It is a **source-built** project (FastAPI + SwiftUI), not a finished commercial installer.

## Components

### Backend (`backend/`)

- `main.py` — FastAPI app, lifespan, model load
- `api/routes.py` — `/api/v1/process-text` and related endpoints
- `models/text_processor.py` — tokenization + generation
- `config/settings.py` — pydantic settings / RAM-aware model pick
- Binds to **localhost:8000** by default

### macOS app (`macos-app/QuillQuip/`)

- Menu bar agent
- Accessibility selection monitoring
- Tooltip UI for operations
- API client → local backend
- Text replacement engine (AX + paste fallback)

### Scripts

- `scripts/setup.sh` — venv + deps + `.env`
- `scripts/run_backend.sh` — start API

## Data flow

```
Text selection
  → Accessibility APIs
  → QuillQuip menu bar app
  → HTTP POST /api/v1/process-text
  → Local Qwen2.5 Instruct
  → Response
  → Replace selection (or clipboard/paste fallback)
```

## Model policy

- Default: `Qwen/Qwen2.5-3B-Instruct`
- Auto-fallback: `Qwen/Qwen2.5-1.5B-Instruct` when RAM &lt; 16GB
- 4-bit bitsandbytes: optional, CUDA-oriented; **off on Mac by default**
- Apple Silicon: prefer MPS

## Privacy

- User text is processed locally
- First-time weight download uses Hugging Face
- Do not change `HOST` to a public interface without understanding the risk

## Status

Working end-to-end loop; tooltip/options and packaging still need work. See [PROJECT_STATUS.md](../PROJECT_STATUS.md) and [CHANGELOG.md](../CHANGELOG.md).

## Historical note

Older drafts targeted “GPT-OSS 20B” and claimed full Phase 7 production readiness. That is **not** the current product reality. This document supersedes those claims.
