---
name: windows-python-powershell-env
description: >-
  Windows and PowerShell 5.1 Python, venv, Git, pytest, and Docker execution
  checklist. Use on Windows before running Python, pytest, ruff, alembic, git,
  or docker compose to prevent Microsoft Store stubs, quote-mangling, and
  missed non-zero exit codes.
---

# Windows & PowerShell 5.1 Execution Checklist

## 1. Resolve the Real Python Interpreter First
1. Never assume bare `python`, `pytest`, `ruff`, `uvicorn`, or `alembic` uses the project environment (Windows App Execution Aliases can intercept `python`, and copied `.venv` folders can reference obsolete user paths).
2. Check workspace `AGENTS.md` first for any pinned interpreter, otherwise check local `.venv\Scripts\python.exe` or `venv\Scripts\python.exe`.
3. Verify the resolved executable before running commands:
   `& $PY -c "import sys; print(sys.executable)"`
4. Invoke tools as modules through the verified interpreter (`& $PY -m pytest ...`, `& $PY -m ruff ...`, `& $PY -m alembic ...`).

## 2. PowerShell 5.1 Quoting, Chaining, & Recursive Search
1. Do not use `&&` in Windows PowerShell 5.1. Chain dependent steps with:
   `cmd1; if ($LASTEXITCODE -eq 0) { cmd2 }`
2. Never pass nested or escaped double-quotes inside `python -c "..."` (PowerShell strips inner quotes when invoking native binaries). Write a short `.py` script or pipe a single-quoted here-string (`@' ... '@ | & $PY -`).
3. Always quote paths containing spaces and pass subprocess arguments as lists (`subprocess.run([...])`), never shell strings.
4. Do not rely on `**` in `Select-String -Path` for recursive traversal in Windows PowerShell 5.1: `**` acts as a single-level directory wildcard there and can silently omit root-level and deeper nested files while returning exit code `0`. Enumerate files explicitly with `Get-ChildItem -Path $dir -Recurse -Filter "*.py" -File | Select-String -Pattern "..."` (excluding heavy directories such as `.venv`, `node_modules`, and build outputs when appropriate).

## 3. Pre-Flight Checks for Docker, Git, & Exit Codes
1. **Docker:** Run `docker info` before `docker compose` or DB-backed E2E scripts. If the daemon is stopped, switch to documented isolated test modes or report the host blocker immediately instead of retrying blindly.
2. **Git:** Run `git status` and `git remote -v` first; verify `gh` exists before calling it (`Get-Command gh -ErrorAction SilentlyContinue`). Resolve `detected dubious ownership` with `safe.directory` only after confirming repository ownership.
3. **Process Exit Codes:** Always inspect `$LASTEXITCODE` alongside printed test summaries. On Windows, teardown races (e.g., sync `TestClient` + `aiosqlite`) can pass assertions yet exit `-1073741819` (`0xC0000005`); report the exact exit code and never claim a clean pass when exit code != `0`.
