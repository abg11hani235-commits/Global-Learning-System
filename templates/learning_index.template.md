# Global Learning Index

> **Canonical Path Contract (`<GEMINI_CONFIG>`):**
> Resolve `<GEMINI_CONFIG>` to `%USERPROFILE%\.gemini\config` (Windows) or `$HOME/.gemini/config` (macOS/Linux) before calling file-reading tools. If resolution fails, return `UNRESOLVED_PATH` and never guess.

> **Intelligent Selective Retrieval Protocol:**
> 1. Inspect the active workspace (`AGENTS.md`, `GEMINI.md`, repo files) and classify the task's technical domain(s).
> 2. Match only the relevant high-confidence row(s) below and read *only* those `SKILL.md` file(s).
> 3. Load a section from `project_profiles.md` *only* when working inside that exact repository.

## Domain Routing Quick-Lookup

| If the task involves... | Retrieve ONLY | Priority / Confidence |
|---|---|---|
| `<Domain or trigger condition>` | `<L-00X>` (`<skill-name>`) | `<High / Medium>` |
| Learning a new lesson or correcting a mistake | `L-000` (`continuous-learning`) | High (approval-gated) |

## Active Global Customizations & Lessons

| ID | Scope | Name / Path | Categories | Summary |
|---|---|---|---|---|
| L-000 | Global Plugin (Rule + Skill) | `<GEMINI_CONFIG>/plugins/continuous-learning/` | Learning Governance | Approval-based continuous learning workflow, proposal gate, backups, verification, and cross-project review. |
| `<L-00X>` | `<Global Skill \| Global Plugin Rule>` | `<GEMINI_CONFIG>/skills/<skill-name>/SKILL.md` | `<Categories>` | `<Concise summary>` |
