# Known Limitations & Untested Boundaries

This document records verified architectural constraints and behaviors that remain **untested** in the current release.

## 1. Untested Environments & Behaviors (`UNTESTED`)
- **Live Top-Level IDE Chat Windows:** Retrieval validation runs executed inside isolated `self` subagent sessions and `define_subagent` proxies; brand-new top-level user IDE chat tabs were not programmatically testable.
- **Live Multi-Workspace IDE Switching:** Automatic directory-scoped `AGENTS.md` injection by the IDE across separate open workspace windows was not tested at runtime (only on-disk `AGENTS.md` isolation and path-targeted subagent non-leakage were checked).
- **macOS / Linux Installer Execution (`scripts/install.sh`):** Authored and statically audited on Windows; runtime execution on macOS and Linux has **not** been tested yet.
- **Third-Party `AGENTS.md` / `SKILL.md` Harnesses:** Behavior outside Google Antigravity depends on each tool's native support for `AGENTS.md`, `SKILL.md`, and progressive disclosure.

## 2. Context-Budget Eviction & Compliance Dependencies
- **Startup `<skills>` Truncation:** When total installed skills exceed the harness context budget, skill descriptions can be omitted from `<skills>` startup metadata (observed directly with `nlp-span-coreference-qa` among `329` installed skills).
- **Mitigation & Residual Risk:** Policy D (`engineering-guardrails/rules/AGENTS.md`) directs agents to read `learning_index.md` before inspecting repo files on specialized tasks. However, because full `SKILL.md` bodies are not auto-injected, retrieval still depends on model compliance with `<user_rules>`.

## 3. Incomplete Post-Approval `self` Regression Scope
- Under `P-GOV-001`, live `self` verification (`~30.3k` startup tokens) re-tested the `3` previously failing tasks (`T5`, `T6`, `T7`) plus pure-algorithm control `T9` (`4` tasks total). Tasks `T1`–`T4`, `T8`, and `T10`–`T12` passed in the `define_subagent` proxy (`~21.8k–21.9k` tokens) prior to applying `P-GOV-001` to `AGENTS.md`, and were not re-run in live `self` afterward.

## 4. Learning History Schema Non-Backward Compatibility
- The 8-column `learning_history.md` schema is **not backward-compatible** with legacy 5-column tables without manual migration. See [CUSTOMIZATION.md](./docs/CUSTOMIZATION.md#3-migrating-from-5-column-to-8-column-learning-history).
