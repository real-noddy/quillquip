# QuillQuip User Guide

How to run and use QuillQuip today — a local macOS writing assistant powered by a local Qwen2.5 instruct model.

> **Note:** QuillQuip is currently **source-built**. There is no polished installer or App Store build yet. You run the Python backend yourself and build/open the macOS app from this repo.

## What QuillQuip does

1. You select text in almost any macOS app
2. A tooltip appears with **Refine**, **Rephrase**, **Shorten**, and **Extend**
3. The app sends that text to a local API on `127.0.0.1:8000`
4. A **local** language model rewrites the text on your Mac
5. QuillQuip replaces the selection (Accessibility APIs, with paste/clipboard fallback when needed)

Your writing is not sent to a third-party completion API. The first backend start may download model weights from Hugging Face; after that, inference is local.

## Requirements

- macOS 12+
- Python 3.9+
- Xcode 14+ (to build the app)
- 16GB RAM recommended for Qwen2.5-3B (auto-falls back to 1.5B under 16GB)
- Accessibility permission for QuillQuip

## Setup

### 1. Install backend dependencies

From the repo root:

```bash
./scripts/setup.sh
```

Or:

```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

### 2. Start the backend

```bash
source venv/bin/activate
./scripts/run_backend.sh
```

Wait until the model finishes loading. Confirm:

```bash
curl http://127.0.0.1:8000/health
```

Leave this terminal running while you use the app.

### 3. Run the macOS app

```bash
cd macos-app
open QuillQuip.xcodeproj
```

Build and run in Xcode, or open an existing build:

```bash
open macos-app/build/QuillQuip.app
```

QuillQuip appears in the **menu bar** (pencil icon). It does not show a Dock icon by default.

### 4. Grant Accessibility access

**System Settings → Privacy & Security → Accessibility** → enable **QuillQuip**.

Without this, selection detection and text replacement will not work.

## Basic usage

1. Select text in Notes, Messages, a browser, an editor, etc.
2. Wait for the QuillQuip tooltip
3. Choose an operation:
   - **Refine** — improve grammar, clarity, and style
   - **Rephrase** — rewrite with different wording
   - **Shorten** — make it more concise
   - **Extend** — add useful detail
4. Review the result, then replace (or copy, if replacement isn’t available)

### Examples

| Operation | Input | Typical result |
|-----------|-------|----------------|
| Refine | `The meeting didnt go good.` | Clearer, corrected sentence |
| Rephrase | `We need to discuss this urgently.` | Same meaning, different wording |
| Shorten | A long verbose paragraph | Shorter version keeping the point |
| Extend | `The project was successful.` | Expanded with more context |

## Menu bar

Use the menu bar icon for:

- Enable / disable QuillQuip
- Backend / accessibility status
- Preferences / settings (when available in your build)
- Quit

If the tooltip never appears, check Accessibility first, then confirm the backend health endpoint responds.

## Model & configuration

Defaults live in `.env` (see `.env.example`):

| Setting | Default | Notes |
|---------|---------|-------|
| `MODEL_NAME` | `Qwen/Qwen2.5-3B-Instruct` | Hugging Face model id |
| `AUTO_SELECT_MODEL_BY_RAM` | `True` | Uses 1.5B if RAM &lt; 16GB |
| `HOST` / `PORT` | `127.0.0.1` / `8000` | Localhost only |
| `MAX_TEXT_LENGTH` | `5000` | Max characters per request |
| `USE_4BIT_QUANTIZATION` | `False` | CUDA-only; leave off on Mac |

On Apple Silicon, inference uses **MPS** when available.

## Privacy

- Inference runs on your machine after model download
- Backend binds to localhost by default
- Accessibility is used only to read the selection and apply the replacement
- Password / secure fields are blocked from replacement

## Limitations (honest)

- Not every app allows Accessibility-based replacement equally well
- First model load can take several minutes and significant disk/RAM
- Tooltip UX and extra options are still being refined
- Backend does **not** auto-start with the app yet — start it manually
- No signed DMG / App Store package in this repo yet

## Getting help

1. See [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
2. Check backend logs in the terminal running `run_backend.sh`
3. Open an issue: [github.com/real-noddy/quillquip/issues](https://github.com/real-noddy/quillquip/issues)

## Related docs

- [README](../README.md) — overview and quick start
- [TROUBLESHOOTING](TROUBLESHOOTING.md) — common failures
- [DEPLOYMENT_GUIDE](DEPLOYMENT_GUIDE.md) — optional packaging / service notes
