# `[SYNTHETIC EXAMPLE]` Workspace Guidelines (`AGENTS.md`)

> **Notice:** This is a **`[SYNTHETIC EXAMPLE]`** showing how to isolate project-specific rules inside a repository root without polluting global rules.

- Use `.venv\Scripts\python.exe` (Windows) or `.venv/bin/python` (macOS/Linux) via `-m pytest` for running tests.
- Keep raw benchmark splits under `data/frozen/` read-only; freeze all threshold tuning strictly on the validation split.
- Never mount `/var/run/docker.sock` or fall back to unisolated host execution in sandbox handlers.
- Always check and report the exact process exit code (`$LASTEXITCODE`) alongside test counts.
