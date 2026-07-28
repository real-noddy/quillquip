# QuillQuip Troubleshooting

Practical fixes for the current source-built QuillQuip setup (local FastAPI + menu bar macOS app + Qwen2.5).

## Quick checks

1. **Backend up?**
   ```bash
   curl http://127.0.0.1:8000/health
   ```
2. **Accessibility enabled?**  
   System Settings → Privacy & Security → Accessibility → QuillQuip
3. **App running?**  
   Pencil icon in the menu bar
4. **Backend started from repo root?**
   ```bash
   source venv/bin/activate
   ./scripts/run_backend.sh
   ```

## Accessibility

### Tooltip never appears / “Accessibility required”

1. Enable QuillQuip under **Accessibility**
2. Quit QuillQuip fully, reopen it, then try selecting text again
3. If it still fails: uncheck QuillQuip in Accessibility, restart the app, and re-enable when prompted
4. After rebuilding/re-signing the app, macOS may treat it as a new binary — grant permission again

### Permission shows enabled but selection still ignored

- Quit and relaunch QuillQuip
- Confirm you are selecting text in an app that exposes selection via Accessibility (most native apps do; some Electron/web apps are flaky)
- Rebuild and reopen the `.app` you actually granted permission to (Xcode builds vs `macos-app/build/QuillQuip.app` can differ)

## Backend / model

### Backend offline / connection failed

QuillQuip does **not** start the backend automatically today.

```bash
cd /path/to/quillquip
source venv/bin/activate
./scripts/run_backend.sh
```

Then:

```bash
curl http://127.0.0.1:8000/health
```

Confirm the app’s API base URL is `http://127.0.0.1:8000` (Preferences → AI Settings, if available).

### Port 8000 already in use

```bash
lsof -i :8000
```

Stop the other process, or change `PORT` in `.env` and update the app endpoint to match.

### Model takes forever / high RAM

- First run downloads Qwen weights from Hugging Face — needs network and disk space
- Default model is **Qwen2.5-3B-Instruct**; under 16GB RAM QuillQuip should auto-select **1.5B**
- Force the smaller model in `.env`:
  ```bash
  MODEL_NAME=Qwen/Qwen2.5-1.5B-Instruct
  AUTO_SELECT_MODEL_BY_RAM=False
  ```
- On Mac, leave `USE_4BIT_QUANTIZATION=False` (bitsandbytes 4-bit is CUDA-oriented)

### Health is up but operations fail

- Wait until model load finishes (logs should show the processor ready)
- Check `/api/v1/model-status` or the health payload for model errors
- Restart the backend after changing `.env`

## Text replacement

### Result appears but text isn’t replaced

Some apps restrict Accessibility writes. QuillQuip tries:

1. Selection-scoped Accessibility replace
2. Paste after reactivating the source app
3. Clipboard fallback when direct replace isn’t possible

Try copying the result and pasting manually. Secure/password fields are intentionally blocked.

### Wrong app / focus stolen

The tooltip is meant to be non-activating. If focus still jumps, dismiss the tooltip (`Esc` if available) and retry. Report the host app name if it reproduces consistently.

## Performance

### Slow responses

- Cold start after model load is slower than warm requests
- Longer selections take longer (`MAX_TEXT_LENGTH` default is 5000)
- Close other heavy apps on 8–16GB machines
- Prefer Apple Silicon + MPS

### App feels unresponsive

- Confirm backend isn’t pegged at 100% CPU during generation
- Disable QuillQuip from the menu bar when you don’t need it
- Check Console.app / backend terminal logs for errors

## Reset / clean start

```bash
# Stop backend (Ctrl+C in its terminal)

# Recreate env from example
cp .env.example .env

# Optional: recreate venv
rm -rf venv
./scripts/setup.sh
./scripts/run_backend.sh
```

Then rebuild/reopen the macOS app and re-check Accessibility.

## Reporting issues

Please include:

- macOS version and chip (Apple Silicon / Intel)
- RAM amount
- Model name from `.env` / health response
- Whether backend health succeeds
- Host app where selection/replacement failed
- Relevant backend log lines

Open issues at: [github.com/real-noddy/quillquip/issues](https://github.com/real-noddy/quillquip/issues)
