# Project status

Honest snapshot of where QuillQuip stands as of the public GitHub release.

## What works

- Select text system-wide → tooltip → local rewrite → replace selection
- Four operations: Refine, Rephrase, Shorten, Extend
- FastAPI backend on localhost with Qwen2.5 Instruct (3B default, 1.5B on lower-RAM Macs)
- Menu bar macOS agent with Accessibility integration
- Health checks and basic preferences / monitoring scaffolding in the app

## What does not (yet)

- Official installer, notarized DMG, or App Store distribution
- Automatic backend launch when the app starts
- Polished, fully refined tooltip options UX
- Guaranteed text replacement in every third-party app
- “Enterprise-grade” production ops (despite older phase docs that claimed otherwise)

## How to run

See the [README](README.md) and [docs/USER_GUIDE.md](docs/USER_GUIDE.md).

```bash
./scripts/setup.sh
source venv/bin/activate
./scripts/run_backend.sh
# then build/run macos-app in Xcode and grant Accessibility
```

## Historical note

Earlier internal milestones referred to “Phase 1–7” and a GPT-OSS 20B target. That model path was never the shipping default. The live stack uses **Qwen2.5 Instruct** locally. Treat old phase-complete marketing language as outdated.

## Next focus

1. Tooltip refinement and richer editing options
2. More reliable replacement across common apps
3. Smoother local developer and end-user startup experience
