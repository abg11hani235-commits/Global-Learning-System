# Isolated Project-Specific Knowledge Profiles (Level 3) — `[SYNTHETIC EXAMPLE]`

> **Notice:** Every entry below is a **`[SYNTHETIC EXAMPLE]`** created solely to demonstrate the Level 3 isolation pattern. No real repositories, user paths, or credentials are included.
> **Boundary Rule:** Never apply a project's paths, dataset assumptions, or domain constraints to unrelated projects. Load only the section matching the active workspace.

## 1. `[SYNTHETIC EXAMPLE]` Acme Document QA (`<WORKSPACE_ROOT>/acme-doc-qa`)
- **Stack:** Python 3.11, FastAPI, Transformer Extractive QA, `pytest`.
- **Constraints & Lessons:** Keep `data/splits/*.parquet` read-only; preserve raw `context` string before character-offset tokenization (no `.strip()` before offset mapping); label raw softmax confidence scores as uncalibrated relative scores.

## 2. `[SYNTHETIC EXAMPLE]` Northwind Sandbox Runner (`<WORKSPACE_ROOT>/northwind-runner`)
- **Stack:** Python 3.12, Docker isolation worker, PostgreSQL, Next.js frontend.
- **Constraints & Lessons:** Fail closed when container isolation is unavailable (never fall back to unisolated host subprocess); never mount `/var/run/docker.sock`; enforce `session_version` bump on password change across all auth entrypoints.
