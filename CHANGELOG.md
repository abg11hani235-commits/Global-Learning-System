# Changelog

All notable milestones for the public **Global Learning System** package are documented here.

## [1.0.0] - 2026-11-26

### Added
- Packaged **2 custom plugins** (`continuous-learning`, `engineering-guardrails`) and **5 global skills** (`continuous-learning`, `nlp-span-coreference-qa`, `windows-python-powershell-env`, `ml-nlp-eval-integrity`, `production-audit-and-security-boundaries`).
- Added canonical `<GEMINI_CONFIG>` path resolution contract and sanitized `learning_index.md`.
- Upgraded distributable `learning_history.md` and `templates/learning_history.template.md` to the **8-column schema** with one `[SYNTHETIC EXAMPLE]` row.
- Extracted standalone `templates/` (`learning_proposal.template.md`, `learning_index.template.md`, `learning_history.template.md`, `project_profiles.template.md`, `workspace_AGENTS.example.md`) and added `examples/`.
- Added 11-file, 10-topic reusable prompt library under `prompts/` and [PROMPTS_CATALOG.md](./PROMPTS_CATALOG.md).
- Added sanitized [VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md) and `experiments/` preserving exact per-phase denominators and untested boundaries.
- Added strictly read-only `scripts/validate_package.py`, unit test suite `scripts/test_validate_package.py`, and non-destructive installers `scripts/install.ps1` and `scripts/install.sh`.
- Added MIT [LICENSE](./LICENSE), [ARCHITECTURE.md](./docs/ARCHITECTURE.md), [HOW_IT_WORKS.md](./docs/HOW_IT_WORKS.md), [INSTALLATION.md](./docs/INSTALLATION.md), [CUSTOMIZATION.md](./docs/CUSTOMIZATION.md), [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md), and catalogs.
