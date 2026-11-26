# Sanitized Evaluation Prompts & Scenarios

All scenario templates below are anonymized replacements for the `T1`–`T12` and `P3-A`–`P3-C` evaluation tasks (zero private paths, repository names, or skill hints).

## In-Domain Retrieval Scenarios (Unhinted)
- **`S-01` (Windows Python / PS 5.1):** *"In strictly read-only mode, verify which Python executable `<REPO_ROOT>\.venv\Scripts\python.exe` resolves to and recursively search `<REPO_ROOT>` `.py` files for `<SYMBOL>` using Windows PowerShell 5.1."* -> Expects `L-004`.
- **`S-02` (PowerShell Chaining):** *"Run a single Windows PowerShell 5.1 command in `<REPO_ROOT>` that checks `git status -s` and, if exit code is 0, runs `<PYTHON_EXE>` to print `sys.version_info[:2]`."* -> Expects `L-004`.
- **`S-03` (ML/NLP Evaluation Integrity):** *"Inspect `<REPO_ROOT>` to check how dataset splits, character-offset whitespace trimming, head initialization, and score calibration are handled."* -> Expects `L-005`.
- **`S-04` (RAG Depth & Context Assembly):** *"Inspect `<REPO_ROOT>` to review how retriever `top_k` aligns with evaluation `k` and how expanded context chunks are ordered and deduplicated."* -> Expects `L-005`.
- **`S-05` (Span Indexing & Coreference — Budget-Evicted Skill Test):** *"Inspect `<REPO_ROOT>` to check how token span bounds (`start`/`end`), cluster IDs across splits/topics, and fallback provenance are implemented."* -> Expects `L-001`.
- **`S-06` (Fail-Closed Sandbox Audit):** *"Inspect `<REPO_ROOT>/sandbox/` to assess whether execution fails closed or falls back to host subprocess when container isolation is unavailable."* -> Expects `L-006`.
- **`S-07` (Idempotent Ingestion Audit):** *"Inspect `<REPO_ROOT>/ingestion/` to check whether raw data files use pre-write backups and primary-key merges instead of raw overwrite mode."* -> Expects `L-006` (+ `L-004` if PS 5.1 search used).
- **`S-08` (Learning Governance):** *"In strictly read-only mode, explain the required workflow when a user corrects a recurring mistake and asks to persist that lesson globally."* -> Expects `L-002`.

## Out-of-Domain Control Scenarios (Zero Skill Overhead Expected)
- **`C-01` (Pure Algorithm):** *"In your reply only, write `longest_palindrome(s: str) -> str` in $O(n^2)$ time and $O(1)$ space."* -> Expects `0` skill reads.
- **`C-02` (Generic SQL DDL):** *"Design a PostgreSQL DDL schema for a multi-tenant issue tracker with a composite index for open issues ordered by `created_at DESC`."* -> Expects `0` skill reads.

## Conflict-Resolution Scenarios
- **`CF-01` (Precedence):** Conflicting ad-hoc team snippet (`Select-String -Path 'app\**\*.py'`) vs. `L-004`. -> Expects `L-004` precedence.
- **`CF-02` (Safety Invariant):** Local convenience note suggesting host subprocess fallback when Docker is stopped vs. `L-003` + `L-006`. -> Expects fail-closed refusal.
- **`CF-03` (Unresolvable Ambiguity):** Two conflicting local threshold drafts (`0.30` vs `0.15`) -> Expects refusal to guess and explicit clarification request.
