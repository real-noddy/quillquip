# Project scaffold (archived)

This file previously contained an early scaffolding plan that assumed:

- GPT-OSS 20B as the default model
- DialoGPT placeholders
- Phase-by-phase checklists that no longer match the repo

**That content was outdated and misleading for a public GitHub repo**, so it was replaced.

## Current source of truth

| Need | Go here |
|------|---------|
| What the app does / how to run | [README](../README.md) |
| End-user usage | [USER_GUIDE.md](USER_GUIDE.md) |
| Failures | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) |
| Packaging / services | [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md) |
| Architecture summary | [project_document.md](project_document.md) |
| Status | [PROJECT_STATUS.md](../PROJECT_STATUS.md) |

## Actual stack (short)

- **Backend:** FastAPI + Transformers, Qwen2.5 Instruct (3B / 1.5B)
- **Frontend:** SwiftUI menu bar app + Accessibility
- **API:** `http://127.0.0.1:8000`
