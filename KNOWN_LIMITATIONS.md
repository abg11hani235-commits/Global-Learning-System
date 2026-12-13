# Known Limitations & Untested Boundaries

This document records verified architectural constraints and behaviors that remain **untested** in the current release.

## 1. Untested Environments & Behaviors (`UNTESTED`)
- **Live Top-Level IDE Chat Windows:** Retrieval validation runs executed inside isolated `self` subagent sessions and `define_subagent` proxies; brand-new top-level user IDE chat tabs were not programmatically testable.
- **Live Multi-Workspace IDE Switching:** Automatic directory-scoped `AGENTS.md` injection by the IDE across separate open workspace windows was not tested at runtime (only on-disk `AGENTS.md` isolation and path-targeted subagent non-leakage were checked).
- **macOS Installer Execution (`scripts/install.sh`):** Runtime execution on macOS (including BSD `mktemp` trailing-`X` behavior, BSD `cp`/`mv`/`shasum`, Apple `/bin/bash 3.2`, and `/private/tmp` physical-path behavior) remains **`NOT-TESTED`** locally (`macos-verify` in [.github/workflows/ci.yml](./.github/workflows/ci.yml) awaits GitHub runner execution). GNU `mktemp` exclusive staging is **`RUNTIME-TESTED`** on Linux WSL2, whereas macOS BSD `mktemp` and Bash `3.2` compatibility rest on **static review only (`STATICALLY-REVIEWED`)** until a real macOS CI run completes. *(See [docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md).)*
- **Third-Party `AGENTS.md` / `SKILL.md` Harnesses:** Behavior outside Google Antigravity depends on each tool's native support for `AGENTS.md`, `SKILL.md`, and progressive disclosure.

## 2. Validator & Windows Privilege Caveats
- **Unsupported Markdown Constructs (`validate_package.py`):** HTML tags (`<a href="...">`, `<img src="...">`) and non-standard URI schemes (other than `http`, `https`, `mailto`, and disallowed `file://`) emit explicit `WARNING` findings rather than being silently ignored.
- **Evidence Taxonomy Distinction:** Static `V-12` checks in [scripts/validate_package.py](./scripts/validate_package.py) enforce structural patterns after comment stripping (`_strip_installer_comments`); they complement rather than replace actual installer runtime test suites.
- **Windows File Symlink Testing:** Standard unprivileged Windows accounts can create directory junctions (`mklink /J`, including dangling junctions after deleting the target directory) without elevation, whereas file/directory symbolic links (`mklink`, `mklink /D`) require Developer Mode or elevated privileges; `Path-05` and `PS-DANGLING-DEST-SYMLINK` test OS file symlinks when permitted and fall back deterministically to real NTFS dangling junctions (with `Test-Path=$false` simulation in `PS-DANGLING-DEST-SYMLINK`) so `[System.IO.File]::GetAttributes` `ReparsePoint` detection runs cleanly on unprivileged hosts.
- **Residual Shell/OS Race Windows & Rename Atomicity (`ACCEPTED-RISK`):** Although both installers re-verify path chains before every write, use exclusive/unique staging paths (`Get-PathObjectState` + unique `.tmp` in `install.ps1`; exclusive `mktemp "${dest}.tmp.$$.XXXXXX"` / `mktemp "${backup_path}.tmp.$$.XXXXXX"` in `install.sh` eliminating the avoidable pre-check-then-`cp` staging race), and `install.sh` validates manifest set parity during `map_tree`, shell/PowerShell primitives without kernel `O_NOFOLLOW`/`openat2` descriptors cannot eliminate microsecond-level kernel check-to-write races if an untrusted actor has concurrent write access inside `<GEMINI_CONFIG>` or the source repo. Same-directory `Move-Item` / `mv` promotions apply to normal single-volume installs; cross-filesystem or power-loss ACID transactions are out of scope.

## 3. Context-Budget Eviction & Compliance Dependencies
- **Startup `<skills>` Truncation:** When total installed skills exceed the harness context budget, skill descriptions can be omitted from `<skills>` startup metadata (observed directly with `nlp-span-coreference-qa` among `329` installed skills).
- **Mitigation & Residual Risk:** Policy D (`engineering-guardrails/rules/AGENTS.md`) directs agents to read `learning_index.md` before inspecting repo files on specialized tasks. However, because full `SKILL.md` bodies are not auto-injected, retrieval still depends on model compliance with `<user_rules>`.

## 4. Incomplete Post-Approval `self` Regression Scope
- Under `P-GOV-001`, live `self` verification (`~30.3k` startup tokens) re-tested the `3` previously failing tasks (`T5`, `T6`, `T7`) plus pure-algorithm control `T9` (`4` tasks total). Tasks `T1`–`T4`, `T8`, and `T10`–`T12` passed in the `define_subagent` proxy (`~21.8k–21.9k` tokens) prior to applying `P-GOV-001` to `AGENTS.md`, and were not re-run in live `self` afterward.

## 5. Learning History Schema Non-Backward Compatibility
- The 8-column `learning_history.md` schema is **not backward-compatible** with legacy 5-column tables without manual migration. See [CUSTOMIZATION.md](./docs/CUSTOMIZATION.md#3-migrating-from-5-column-to-8-column-learning-history).
