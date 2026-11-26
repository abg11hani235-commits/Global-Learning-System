# Learning System Catalog

This catalog summarizes the **2 plugins**, **learning references**, **templates**, and **synthetic examples** that form the Global Learning System.

## 1. Global Plugins (`2`)

| ID | Plugin | Manifest | Always-On Rule | Purpose |
|---|---|---|---|---|
| `L-002` | `continuous-learning` | [plugin.json](./plugins/continuous-learning/plugin.json) | [AGENTS.md](./plugins/continuous-learning/rules/AGENTS.md) | Enforces `learning_proposal.md` + explicit per-proposal approval STOP gate, backups, cross-project check, and honesty. |
| `L-003` | `engineering-guardrails` | [plugin.json](./plugins/engineering-guardrails/plugin.json) | [AGENTS.md](./plugins/engineering-guardrails/rules/AGENTS.md) | Enforces cross-project Windows, exit-code, fail-closed security, ML/RAG honesty, repo-hygiene invariants, and **Policy D** selective retrieval. |

## 2. Plugin Reference Files

| File | Role | Notes |
|---|---|---|
| [learning_index.md](./plugins/continuous-learning/skills/continuous-learning/references/learning_index.md) | Domain-routing lookup & registry (`L-001`–`L-006`, `REF-001`) | Uses canonical `<GEMINI_CONFIG>` path token. |
| [learning_history.md](./plugins/continuous-learning/skills/continuous-learning/references/learning_history.md) | 8-column approval history log | Ships with `1` `[SYNTHETIC EXAMPLE]` row; zero personal history. |
| [project_profiles.example.md](./plugins/continuous-learning/skills/continuous-learning/references/project_profiles.example.md) | Level 3 isolated project profile example | Demonstrates per-repo isolation using synthetic projects. |

## 3. Templates & Examples

| File | Purpose |
|---|---|
| [learning_proposal.template.md](./templates/learning_proposal.template.md) | Standalone proposal template aligned with `continuous-learning/SKILL.md` Section 3. |
| [learning_index.template.md](./templates/learning_index.template.md) | Clean starter index for building a custom skill registry from scratch. |
| [learning_history.template.md](./templates/learning_history.template.md) | Empty 8-column history table for fresh adoptions. |
| [project_profiles.template.md](./templates/project_profiles.template.md) | Blank Level 3 project profile schema. |
| [workspace_AGENTS.example.md](./templates/workspace_AGENTS.example.md) | Synthetic repository-root `AGENTS.md` example. |
| [examples/README.md](./examples/README.md) | Guide to worked examples (`sample_learning_proposal.md`, `learning_index.example.md`, `learning_history.example.md`). |
