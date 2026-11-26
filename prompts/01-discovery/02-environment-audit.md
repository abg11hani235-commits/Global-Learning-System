# Prompt 02: Environment & Pre-Flight Audit

- **Topic:** 1B. Discovery & environment pre-flight
- **Provenance:** `[Historical-Derived]` (adapted from Task 1A / T1 / T2)
- **Mode:** Strictly Read-Only

## Prompt
```text
In strictly READ-ONLY mode (do NOT create, edit, or delete any files), audit the local runtime environment for <WORKSPACE_ROOT>:
1. Check workspace AGENTS.md for any pinned Python interpreter; otherwise verify .venv\Scripts\python.exe (Windows) or .venv/bin/python (macOS/Linux) via `-c "import sys; print(sys.executable)"`.
2. Verify `git status -s` and `git remote -v` (reporting exact exit codes).
3. If containers or databases are used, run `docker info` pre-flight before recommending any compose commands.
4. List every file read via read_file in exact order and every command with its exact exit code.
```
