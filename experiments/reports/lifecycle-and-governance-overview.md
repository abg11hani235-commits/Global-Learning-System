# Lifecycle & Retrieval Governance Overview (Sanitized)

This report summarizes the empirical engineering process used to validate the **Global Learning System** across controlled subagent runs, while omitting private repository names, local paths, and unpublished project findings.

## 1. Selective Retrieval Diagnosis
Initial testing across `10` domain-diverse tasks (`8` in-domain, `2` out-of-domain controls) in isolated `self` subagents (`~30.4k` startup tokens) showed:
- **`5 / 8` (`62.5%`)** in-domain skill recall under the baseline retrieval rule (`Policy A`).
- **`3 / 8` (`37.5%`)** missed retrievals (`T5` on a budget-evicted NLP span skill; `T6` and `T7` on security/ingestion tasks).
- **`0 / 10` (`0.0%`)** irrelevant global skill loads.

Root-cause inspection of tool transcripts identified three architectural causes:
1. Immediate repo enumeration jumps bypassing `learning_index.md`.
2. Context-budget truncation hiding a registered skill from `<skills>` metadata.
3. Always-on rule summaries acting as false-sufficiency shortcuts over full `SKILL.md` checklists.

## 2. Policy D Redesign & Verification
Updating `engineering-guardrails/rules/AGENTS.md` to **Policy D** (explicitly warning about budget-evicted skills and partial-summary substitution, and requiring `learning_index.md` lookup before repo inspection on specialized tasks while skipping general tasks) raised target skill recall on the `3` previously failing tasks (`T5`–`T7`) from `0 / 6` (`0%` across Phase 3 + reconstruction) to **`3 / 3`** in live `self` verification (`~30.3k` tokens), with **`0`** file reads on pure-algorithm control `T9` and **`0 / 4`** irrelevant loads.

## 3. Lifecycle Verification
- **Real-Mistake Cycle:** A live Windows PowerShell 5.1 `Select-String -Path "...\**\*.py"` silent-omission bug was diagnosed, proposed via the approval gate, persisted with timestamped `.bak` backups (`0` unrelated files touched), read back from disk, and autonomously retrieved (`1 / 1`) in a fresh isolated `self` subagent.
- **Simulated Cycle:** A simulated CSV UTF-8 BOM correction verified steps 1–6 (recognition, index check, proposal draft, STOP gate, zero writes) without modifying disk configs.

## 4. Untested Boundaries
Top-level IDE user chat windows, live multi-workspace IDE `AGENTS.md` switching, full `12`-task live `self` re-testing post-`P-GOV-001`, and **macOS** installer runtime execution (`install.sh` on Apple `/bin/bash` `3.2`) remain **`UNTESTED`** *(Linux installer runtime execution was subsequently verified on WSL2 Ubuntu and GitHub Actions `ubuntu-latest`; see [VALIDATION_SUMMARY.md](../../docs/VALIDATION_SUMMARY.md))*.
