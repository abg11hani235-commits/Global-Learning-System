# Architecture Overview

The **Global Learning System** uses a **3-Layer Progressive-Disclosure Memory Model** to give coding agents persistent engineering discipline without overflowing startup context budgets or leaking project-specific rules across repositories.

## 1. Three-Layer Memory Model

| Layer | Packaged Location | Loaded When | Purpose |
|---|---|---|---|
| **Layer 1: Always-On Invariants** | `plugins/continuous-learning/rules/AGENTS.md` & `plugins/engineering-guardrails/rules/AGENTS.md` | Session startup (`<user_rules>`) | Compact rules (`4,334 B` / `~4.3 KB` combined) enforcing approval-gated learning, Windows/security/ML invariants, and **Policy D** selective retrieval. |
| **Layer 2A: Selective Routing Index** | `plugins/continuous-learning/skills/continuous-learning/references/learning_index.md` | Task start (on specialized engineering tasks) | Maps domain keywords to `L-001`–`L-006` and `REF-001`, keeping budget-evicted skills discoverable. |
| **Layer 2B: Specialized Skills** | `plugins/continuous-learning/skills/continuous-learning/SKILL.md` & `skills/*/SKILL.md` | On-demand via `read_file` | Focused `~2.5–3.1 KB` domain checklists loaded *only* when matched. |
| **Layer 2C: Audit History** | `.../references/learning_history.md` | During approved learning updates | Append-only 8-column log of approved lessons. |
| **Layer 3: Isolated Project Context** | `<WORKSPACE_ROOT>/AGENTS.md` (+ optional local `project_profiles.md`) | *Only* inside matching workspace | Pinned interpreters, frozen datasets, and repo-specific constraints. |

## 2. Canonical Path Contract (`<GEMINI_CONFIG>`)
All repository documentation and rules refer to the global customization root using `<GEMINI_CONFIG>`:
- **Windows:** `%USERPROFILE%\.gemini\config`
- **macOS / Linux:** `$HOME/.gemini/config`

`<GEMINI_CONFIG>` is documentation notation, not a literal filesystem path. Agents must resolve `<GEMINI_CONFIG>` from the active environment before calling file-reading tools or shell commands, and return `UNRESOLVED_PATH` if resolution fails rather than guessing.

## 3. Why Policy D Selective Retrieval Exists
When total installed skills grow large, harness context limits omit excess skill descriptions from `<skills>` startup metadata (observed directly when `nlp-span-coreference-qa` was evicted among `329` installed skills). **Policy D** (`engineering-guardrails/rules/AGENTS.md`) solves two failure modes simultaneously:
1. Directs the agent to read `learning_index.md` *before* jumping into repository files on specialized engineering tasks (recovering budget-evicted skills).
2. Instructs the agent not to treat always-on rule summaries as substitutes for full `SKILL.md` checklists.
3. Explicitly skips index/skill reads on unrelated general tasks (such as pure algorithms or standalone SQL DDL), avoiding unnecessary token overhead.
