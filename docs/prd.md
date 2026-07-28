# QuillQuip — product / design notes

Living design summary for the **current** application. For setup, see the [README](../README.md).

## Problem

Writers constantly polish short snippets across apps (email, chat, docs). Cloud writing tools send that text off-device. QuillQuip keeps the loop local.

## Product

**QuillQuip** is a macOS menu bar assistant:

1. Detect text selection via Accessibility
2. Offer Refine / Rephrase / Shorten / Extend
3. Rewrite with a local instruct model
4. Replace the selection in place when possible

## Technical approach

| Layer | Choice |
|-------|--------|
| App | SwiftUI menu bar agent (`LSUIElement`) |
| Backend | FastAPI on `127.0.0.1:8000` |
| Model | Qwen2.5-3B-Instruct (1.5B if RAM &lt; 16GB) |
| Runtime | Hugging Face Transformers; MPS on Apple Silicon |
| Privacy | Local inference after model download; localhost API |

## Non-goals (for now)

- Cloud-hosted inference by default
- Shipping a polished App Store binary in this repo revision
- Guaranteeing identical AX behavior in every Electron/web app

## Success criteria (MVP)

- [x] Local refine/rephrase/shorten/extend path works end-to-end
- [x] Selection → tooltip → API → replace works in common native apps
- [x] No third-party completion API for user text
- [ ] Tooltip options feel polished enough for daily use
- [ ] Backend starts with less manual ceremony
- [ ] Broader replacement reliability

## Open questions

- Optional larger models (MLX / quantized) for machines that can host them
- How much operation customization (tone, length knobs) belongs in the tooltip vs Preferences
