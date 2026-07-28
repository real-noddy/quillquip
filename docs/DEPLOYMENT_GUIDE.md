# QuillQuip Deployment Guide

Honest notes for running and optionally packaging QuillQuip.

> QuillQuip is primarily a **local development / source-run** project today. There is no production App Store release or fully automated installer path yet. Prefer the [README](../README.md) quick start unless you are deliberately packaging for yourself.

## Architecture

| Component | Role |
|-----------|------|
| FastAPI backend | Local inference on `127.0.0.1:8000` |
| SwiftUI menu bar app | Selection, tooltip, replace |
| Model | `Qwen/Qwen2.5-3B-Instruct` (1.5B fallback under 16GB RAM) |

All inference is local after Hugging Face model download. Do not expose the backend to the public internet without additional hardening.

## Recommended: run from source (local Mac)

```bash
git clone https://github.com/real-noddy/quillquip.git
cd quillquip
./scripts/setup.sh
source venv/bin/activate
./scripts/run_backend.sh
```

In another step, build/run the macOS app from `macos-app/QuillQuip.xcodeproj`, then enable Accessibility.

Config: copy `.env.example` → `.env`.

```bash
HOST=127.0.0.1
PORT=8000
DEBUG=True
MODEL_NAME=Qwen/Qwen2.5-3B-Instruct
AUTO_SELECT_MODEL_BY_RAM=True
MIN_RAM_GB_FOR_3B=16.0
USE_4BIT_QUANTIZATION=False
API_TIMEOUT=90
MAX_TEXT_LENGTH=5000
```

## Optional: launchd service (macOS)

A sample plist lives at `deployment/macos/com.quillquip.backend.plist`. Treat it as a **template** — edit paths to your checkout and venv before installing.

Typical flow:

1. Point `ProgramArguments` at your venv’s Python and `backend/main.py` (or `scripts/run_backend.sh`)
2. Set `WorkingDirectory` to the repo root
3. Load with `launchctl`

Verify:

```bash
curl http://127.0.0.1:8000/health
```

A Linux systemd unit sample is under `deployment/linux/quillquip-backend.service` (also a template).

## Optional: Docker

`docker/` contains experimental packaging for the **backend only**. The macOS Accessibility app still must run on macOS.

Default compose env should use Qwen, not legacy DialoGPT:

```yaml
MODEL_NAME=Qwen/Qwen2.5-3B-Instruct
HOST=127.0.0.1   # prefer localhost publishing; avoid 0.0.0.0 on shared networks
```

Notes:

- GPU/MPS inside Docker on Mac is limited — native `./scripts/run_backend.sh` is usually better on Apple Silicon
- Image size and first model download are large
- Keep the API bound to localhost when possible

## Optional: macOS app packaging

Scripts under `scripts/build_macos_installer.sh` are **experimental**. Expectations:

- You need a valid Apple Developer identity for signed distribution
- Notarization is required for smooth Gatekeeper installs
- This repo does not currently ship official DMGs or releases

For personal use, building from Xcode or opening `macos-app/build/QuillQuip.app` is enough.

## Security

- Keep `HOST=127.0.0.1` unless you know why you’re changing it
- Do not commit `.env` (gitignored)
- Accessibility permission is powerful — only grant it to builds you trust
- Never send user text to external completion APIs from this project’s default path

## Storage / hardware (realistic)

| Item | Rough size |
|------|------------|
| Repo + Python deps | a few GB |
| Qwen2.5-1.5B weights | ~3GB |
| Qwen2.5-3B weights | ~6GB+ |
| Runtime RAM | several GB (3B prefers 16GB+ machines) |

## Monitoring

Backend:

```bash
curl http://127.0.0.1:8000/health
curl http://127.0.0.1:8000/docs   # local OpenAPI UI
```

App: menu bar status + Console.app / Xcode logs.

## Updating

```bash
git pull
source venv/bin/activate
pip install -r requirements.txt
# rebuild macOS app in Xcode if Swift sources changed
./scripts/run_backend.sh
```

## Related

- [USER_GUIDE.md](USER_GUIDE.md)
- [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
- [README](../README.md)
