# Global Learning System

An approval-gated, context-budget-safe persistent learning and engineering guardrails framework for AI coding agents (built for **Google Antigravity** and adaptable to compatible `AGENTS.md` / `SKILL.md` environments).

> **Quick Start:** Read [START_HERE.md](./START_HERE.md) or jump directly to [Installation Guide](./docs/INSTALLATION.md).

---

## Why This Exists

AI coding agents repeatedly hit the same environment, evaluation, and security traps across projects, while stuffing every rule into always-on prompts overflows context budgets and leaks project-specific assumptions into unrelated repositories.

The **Global Learning System** solves this with a **3-Layer Progressive-Disclosure Architecture**:

1. **Layer 1 — Always-On Global Invariants (`< 4 KB` total):** Two lightweight plugins (`continuous-learning` and `engineering-guardrails`) inject core approval gates, safety invariants, and the **Policy D** selective-retrieval trigger into `<user_rules>`.
2. **Layer 2 — Selective Index + Specialized Skills:** A compact [learning_index.md](./plugins/continuous-learning/skills/continuous-learning/references/learning_index.md) maps task domains to `5` focused `SKILL.md` runbooks so agents load *only* what a task needs—even when context-budget truncation hides skill descriptions from startup metadata.
3. **Layer 3 — Isolated Workspace Rules:** Project-specific rules live exclusively in each repository's `AGENTS.md` (and optional local `project_profiles.md`), never leaking across unrelated codebases.

---

## Core Components

- **2 Global Plugins:**
  - [continuous-learning](./plugins/continuous-learning/plugin.json) — Approval-first learning governance (`learning_proposal.md` + STOP gate + timestamped `.bak` backups + disk read-back verification).
  - [engineering-guardrails](./plugins/engineering-guardrails/plugin.json) — Windows/PowerShell 5.1, exit-code, fail-closed security, ML/RAG evaluation honesty, repo hygiene, and Policy D retrieval gate.
- **5 Reusable Skills:** `continuous-learning`, `windows-python-powershell-env`, `ml-nlp-eval-integrity`, `production-audit-and-security-boundaries`, and `nlp-span-coreference-qa` (see [SKILLS_CATALOG.md](./SKILLS_CATALOG.md)).
- **Templates, Prompt Library, & Worked Examples:** [templates/](./templates/learning_proposal.template.md), [prompts/](./PROMPTS_CATALOG.md), and [examples/](./examples/README.md).
- **Read-Only Validator & Non-Destructive Installers:** [validate_package.py](./scripts/validate_package.py), [install.ps1](./scripts/install.ps1), and [install.sh](./scripts/install.sh).

---

## Empirical Validation Highlights (Honest Scope)

- In controlled subagent testing, upgrading the selective-retrieval gate to **Policy D** raised skill retrieval on previously missed domain tasks (`T5`–`T7`) from `0 / 6` (`0%` pre-fix baseline in `self` subagents) to `3 / 3` in live `self` verification (with `0` irrelevant loads and `0` reads on pure-algorithm control `T9`), and `10 / 10` in-domain recall across `T1`–`T12` in a `define_subagent` proxy (`~21.8k–21.9k` tokens).
- **Important Boundaries:** Live top-level IDE chat windows, live multi-workspace IDE switching, and macOS/Linux execution of `install.sh` remain **untested** in this environment. See [VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md).

---

## License & Disclaimer

Licensed under the [MIT License](./LICENSE) for original plugins, skills, templates, prompts, documentation, and scripts in this repository. External runtimes, tools, and trademarks (including Google Antigravity, Python, PowerShell, Docker, and Git) belong to their respective owners and are not bundled or relicensed.
