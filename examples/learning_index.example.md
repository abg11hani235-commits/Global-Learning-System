# Global Learning Index (`[SYNTHETIC EXAMPLE]`)

> **Notice:** **`[SYNTHETIC EXAMPLE]`** — Distributable example demonstrating `<GEMINI_CONFIG>` resolution and selective routing. Never overwrite a user's existing `learning_index.md` automatically.

## Domain Routing Quick-Lookup

| If the task involves... | Retrieve ONLY | Priority / Confidence |
|---|---|---|
| Windows PowerShell 5.1, Python `.venv`, `pytest`, Git CLI, Docker | `L-004` (`windows-python-powershell-env`) | High |
| ML/NLP/RAG evaluation, thresholds, context assembly, concurrency | `L-005` (`ml-nlp-eval-integrity`) | High |
| Span extraction / cross-document coreference / `nbconvert` | `L-001` (`nlp-span-coreference-qa`) | High |
| Fail-closed sandboxes, auth/upload hardening, ingestion, repo hygiene | `L-006` (`production-audit-and-security-boundaries`) | High |
| Matching a synthetic example profile | `REF-001` (`../plugins/continuous-learning/skills/continuous-learning/references/project_profiles.example.md`) | Example Only |
| Capturing a new lesson | `L-002` (`continuous-learning`) | High (approval-gated) |

## Active Global Customizations & Lessons

| ID | Scope | Name / Path | Categories | Summary |
|---|---|---|---|---|
| L-001 | Global Skill | `<GEMINI_CONFIG>/skills/nlp-span-coreference-qa/SKILL.md` | NLP, Spans, Jupyter | Span indexing, fallback provenance, normalization, hierarchy validation, `nbconvert` CWD. |
| L-002 | Global Plugin | `<GEMINI_CONFIG>/plugins/continuous-learning/` | Learning Governance | Approval-gated continuous learning workflow, backups, verification. |
| L-003 | Global Plugin Rule | `<GEMINI_CONFIG>/plugins/engineering-guardrails/rules/AGENTS.md` | Windows, QA, Security, ML, Git | Always-on invariants + Policy D selective retrieval gate. |
| L-004 | Global Skill | `<GEMINI_CONFIG>/skills/windows-python-powershell-env/SKILL.md` | Windows, Python, PS 5.1 | Interpreter verification, PowerShell 5.1 syntax, `Select-String`, pre-flight checks, exit codes. |
| L-005 | Global Skill | `<GEMINI_CONFIG>/skills/ml-nlp-eval-integrity/SKILL.md` | ML, NLP, RAG | Split isolation, shortcut ablations, depth parity, `seen_cids`, char offsets, `RLock`. |
| L-006 | Global Skill | `<GEMINI_CONFIG>/skills/production-audit-and-security-boundaries/SKILL.md` | Security, Ingestion, Wiring | Fail-closed sandboxes, uniform entrypoints, backup-first ingestion, repo hygiene. |
| REF-001 | Reference Example | `../plugins/continuous-learning/skills/continuous-learning/references/project_profiles.example.md` | Level 3 Example | Synthetic isolated per-project profile examples. |
