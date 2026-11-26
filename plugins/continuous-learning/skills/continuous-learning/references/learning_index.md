# Global Learning Index

> **Canonical Path Contract (`<GEMINI_CONFIG>`):**
> `<GEMINI_CONFIG>` is documentation notation, not a literal filesystem path. Before calling any file-reading tool or shell command, resolve it to `%USERPROFILE%\.gemini\config` (Windows) or `$HOME/.gemini/config` (macOS/Linux). If resolution fails, return `UNRESOLVED_PATH` and never guess.

> **Intelligent Selective Retrieval Protocol (Context-Budget Safe):**
> Because `<skills>` can exceed the startup context budget, **never** bulk-load all skills or all historical records. At task start:
> 1. Inspect the active workspace (`AGENTS.md`, `GEMINI.md`, repo files) and classify the task's technical domain(s).
> 2. Match only the relevant high-confidence row(s) below and read *only* those `SKILL.md` file(s) via `read_file`.
> 3. Load a section from a local `project_profiles.md` (if present; see `./project_profiles.example.md` for format) *only* when working inside that exact repository; never transfer project-specific constraints to unrelated workspaces.

## Domain Routing Quick-Lookup

| If the task involves... | Retrieve ONLY | Priority / Confidence |
|---|---|---|
| Windows PowerShell 5.1, Python `.venv`, `pytest`/`ruff`/`alembic`, Git CLI, Docker Desktop | `L-004` (`windows-python-powershell-env`) | High (multi-session verified) |
| ML/NLP/RAG training, evaluation, thresholds, chunk expansion, span offsets, model serving concurrency | `L-005` (`ml-nlp-eval-integrity`) | High (multi-project verified) |
| Span extraction / cross-document coreference / token bounds / `nbconvert` | `L-001` (`nlp-span-coreference-qa`) | High (verified) |
| Sandboxes, Docker isolation, auth/upload/locale-PII hardening, ingestion pipelines, UI-to-API wiring, pre-push doc/repo audits | `L-006` (`production-audit-and-security-boundaries`) | High (multi-audit verified) |
| Matching a profiled local repository (when a local `project_profiles.md` exists) | `REF-001` (`./project_profiles.example.md` schema) + repo `AGENTS.md` | High (isolated per repo) |
| Learning a new lesson or correcting a mistake | `L-002` (`continuous-learning`) | High (approval-gated) |

## Active Global Customizations & Lessons

| ID | Scope | Name / Path | Categories | Summary |
|---|---|---|---|---|
| L-001 | Global Skill | `<GEMINI_CONFIG>/skills/nlp-span-coreference-qa/SKILL.md` | NLP, Span Indexing, Jupyter | Span boundary verification (`start == end`), fallback provenance preservation, bracket-aware normalization, cluster/hierarchy separation, config parity, `nbconvert` CWD setup. |
| L-002 | Global Plugin (Rule + Skill) | `<GEMINI_CONFIG>/plugins/continuous-learning/` | Learning Governance | Approval-based continuous learning workflow, proposal gate, backups, verification, and cross-project review. |
| L-003 | Global Plugin Rule | `<GEMINI_CONFIG>/plugins/engineering-guardrails/rules/AGENTS.md` | Windows, QA, Security, ML, Git | Always-on invariants + pre-inspection index gate requiring full matched `SKILL.md` verification (including budget-excluded skills) without substituting summary bullets. |
| L-004 | Global Skill | `<GEMINI_CONFIG>/skills/windows-python-powershell-env/SKILL.md` | Windows, Python, PS 5.1, Docker, Git | Verify venv/configured Python, avoid MS Store stub, `&&`/quote mangling & PS 5.1 `Select-String -Path` `**` non-recursive globbing, pre-flight Docker/Git checks, Windows `0xC0000005` exit-code handling. |
| L-005 | Global Skill | `<GEMINI_CONFIG>/skills/ml-nlp-eval-integrity/SKILL.md` | ML, NLP, RAG, Concurrency | Split-exposure honesty, shortcut ablations, untrained-head & calibration disclosure, depth-matched RAG eval, seed-first `ContextAssembler`, char-offset preservation, `RLock` model lease lifecycles. |
| L-006 | Global Skill | `<GEMINI_CONFIG>/skills/production-audit-and-security-boundaries/SKILL.md` | Security, Ingestion, Full-Stack, Docs | Fail-closed sandboxes, uniform auth/upload/locale-PII hardening, idempotent backup-first ingestion, UI-to-API wiring & doc reconciliation. |
| REF-001 | Reference Example | `./project_profiles.example.md` | Level 3 Project Index | Synthetic template demonstrating isolated per-project architecture, stack, and constraints (never apply one repo's rules to another). |
