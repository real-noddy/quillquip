# QuillQuip

Privacy-first macOS writing assistant. Select text in almost any app, refine it with a **local** language model, and replace the selection — no cloud inference.

[![macOS](https://img.shields.io/badge/macOS-12.0%2B-blue)](https://developer.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5%2B-orange)](https://swift.org)
[![Python](https://img.shields.io/badge/Python-3.9%2B-blue)](https://www.python.org/)

**Repo:** [github.com/real-noddy/quillquip](https://github.com/real-noddy/quillquip)

## What it does

QuillQuip is a **menu bar app** plus a **local FastAPI backend**:

1. You highlight text in Messages, Notes, browsers, editors, etc.
2. A tooltip appears with four operations: **Refine**, **Rephrase**, **Shorten**, **Extend**
3. The macOS app sends the selection to `http://127.0.0.1:8000`
4. A local **Qwen2.5 Instruct** model rewrites the text on-device
5. QuillQuip replaces the selection via Accessibility APIs (with clipboard/paste fallback when needed)

All inference stays on your Mac. The first run may download model weights from Hugging Face; after that, processing is local.

## Current status

This is an **early, source-built** project — not a polished App Store / DMG product yet.

| Works today | Still rough |
|-------------|-------------|
| Select → tooltip → local rewrite → replace | Tooltip UX and options need more refinement |
| Menu bar agent (`LSUIElement`) | No packaged installer / auto-start backend |
| Qwen2.5-3B (or 1.5B on low-RAM Macs) | Broader app compatibility for replacement |
| Health checks + localhost API | Docs beyond this README may be outdated |

## Requirements

- **macOS** 12+ (Apple Silicon recommended)
- **Xcode** 14+ (to build the app)
- **Python** 3.9+
- **RAM**: 16GB+ recommended for Qwen2.5-3B; machines under 16GB auto-fall back to Qwen2.5-1.5B
- **Disk**: several GB free for model weights (first download)
- **Accessibility** permission for QuillQuip

## Quick start (from source)

### 1. Clone and set up Python

```bash
git clone https://github.com/real-noddy/quillquip.git
cd quillquip
./scripts/setup.sh
```

Or manually:

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
cp .env.example .env   # if you don't already have a .env
```

### 2. Start the backend

```bash
source venv/bin/activate
./scripts/run_backend.sh
```

The API listens on **`127.0.0.1:8000`**. First launch downloads and loads the model (can take a few minutes). Check readiness:

```bash
curl http://127.0.0.1:8000/health
```

### 3. Build and run the macOS app

```bash
cd macos-app
open QuillQuip.xcodeproj
```

Build and run from Xcode, or use an existing build:

```bash
open macos-app/build/QuillQuip.app
```

### 4. Grant Accessibility access

**System Settings → Privacy & Security → Accessibility** → enable **QuillQuip**.

Then select text in another app; the tooltip should appear near the selection.

## Text operations

| Operation | Behavior |
|-----------|----------|
| **Refine** | Improve grammar, clarity, and style |
| **Rephrase** | Rewrite with different wording/structure |
| **Shorten** | Make the text more concise |
| **Extend** | Expand with useful detail |

Operations are exposed by the backend at `POST /api/v1/process-text` and mirrored in the Swift `APIClient`.

## Architecture

```
┌──────────────────────┐         HTTP localhost          ┌─────────────────────────┐
│  QuillQuip.app       │ ───────────────────────────────► │  FastAPI (port 8000)    │
│  SwiftUI menu bar    │                                  │  Hugging Face Transformers│
│  Accessibility APIs  │ ◄─────────────────────────────── │  Qwen2.5 Instruct (local)│
└──────────────────────┘                                  └─────────────────────────┘
```

| Piece | Role |
|-------|------|
| **macOS app** | Detects selection, shows tooltip, calls API, replaces text |
| **Backend** | Loads model, runs inference, returns rewritten text |
| **Model** | Default `Qwen/Qwen2.5-3B-Instruct`; auto `Qwen/Qwen2.5-1.5B-Instruct` if RAM &lt; 16GB |

On Apple Silicon, inference uses **MPS** when available. **4-bit bitsandbytes quantization is CUDA-only** and is off by default on Mac (see `.env.example`).

## Configuration

Copy `.env.example` to `.env` in the project root. Important knobs:

| Variable | Default | Meaning |
|----------|---------|---------|
| `MODEL_NAME` | `Qwen/Qwen2.5-3B-Instruct` | Hugging Face model id |
| `AUTO_SELECT_MODEL_BY_RAM` | `True` | Downgrade to 1.5B under 16GB RAM |
| `HOST` / `PORT` | `127.0.0.1` / `8000` | Bind address (localhost only) |
| `MAX_TEXT_LENGTH` | `5000` | Max input characters |
| `API_TIMEOUT` | `90` | Client/server timeout budget (seconds) |
| `USE_4BIT_QUANTIZATION` | `False` | Enable only on CUDA machines |

## Project layout

```
quillquip/
├── backend/
│   ├── main.py                 # FastAPI app + lifespan / model load
│   ├── api/routes.py           # /api/v1 endpoints
│   ├── models/text_processor.py
│   ├── config/settings.py
│   └── utils/
├── macos-app/
│   ├── QuillQuip.xcodeproj
│   └── QuillQuip/              # SwiftUI app sources
├── scripts/
│   ├── setup.sh
│   ├── run_backend.sh
│   └── …
├── docs/                       # Extra docs (may lag the code)
├── .env.example
└── requirements.txt
```

Useful API routes:

- `GET /health` — server + model readiness
- `POST /api/v1/process-text` — run an operation
- `GET /api/v1/operations` — list operations
- `GET /api/v1/model-status` — model details

## Privacy

- Inference runs **locally** after the model is downloaded
- Backend binds to **localhost** by default
- Your selected text is not sent to a third-party completion API
- Accessibility permission is required so QuillQuip can read the selection and write the replacement

## Troubleshooting

**Tooltip never appears**  
Enable QuillQuip under **System Settings → Privacy & Security → Accessibility**. Confirm the menu bar pencil icon is present and the app isn’t disabled.

**Backend connection failed**  
Start `./scripts/run_backend.sh` and wait until the model finishes loading. Verify `curl http://127.0.0.1:8000/health`.

**Slow or high memory use**  
First load downloads weights. On &lt;16GB RAM the app should use 1.5B automatically; you can also set `MODEL_NAME=Qwen/Qwen2.5-1.5B-Instruct` in `.env`.

**Replacement didn’t apply**  
Some apps restrict Accessibility writes. QuillQuip tries selection-scoped AX replace, then paste with app reactivation. Secure/password fields are blocked on purpose.

## Development notes

- Prefer Apple Silicon + 16GB+ RAM for the 3B model
- Backend venv lives at the **repo root** (`venv/`), not inside `backend/`
- Run backend from the project root via `./scripts/run_backend.sh`
- The app is a menu bar agent (no Dock icon by design)

## Related docs

- [User Guide](docs/USER_GUIDE.md)
- [Troubleshooting](docs/TROUBLESHOOTING.md)
- [Deployment notes](docs/DEPLOYMENT_GUIDE.md)
- [Changelog](CHANGELOG.md)
- [Project status](PROJECT_STATUS.md)

## Contributing

Issues and PRs are welcome at [github.com/real-noddy/quillquip](https://github.com/real-noddy/quillquip).

## Acknowledgments

- [Qwen2.5](https://huggingface.co/Qwen) for the instruct models
- Apple Accessibility APIs
- FastAPI and Hugging Face Transformers
