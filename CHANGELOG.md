# Changelog

All notable milestones for the public **Global Learning System** package are documented here.

## [Unreleased — Post-v1.0.2 Hardening & Repo Hygiene] - 2026-12-13

### Added & Hardened (`GLS-EOL-HARDENING-008` — 2026-12-13)
- Added [.gitattributes](./.gitattributes) (`*.sh text eol=lf`) to prevent Windows `core.autocrlf=true` checkout conversion or `LF will be replaced by CRLF` warnings on POSIX shell scripts while leaving all existing `i/lf`-indexed non-shell files unchanged.
- Added `V-15` in [scripts/validate_package.py](./scripts/validate_package.py) to fail closed when any `*.sh` working-tree file contains CR (`0x0D`) bytes, plus negative regression test `test_42_shell_script_cr_bytes_rejected` (`42` validator unit tests in [scripts/test_validate_package.py](./scripts/test_validate_package.py)).
- Registered [.gitattributes](./.gitattributes) in [MANIFEST.md](./MANIFEST.md) (`95` tracked files; runtime payload unchanged at `12` files and Layer 1 unchanged at `4,334 B`) and synchronized counts across [README.md](./README.md), [docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md), and [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md).

### Changed & Hardened (`GLS-NEXT-RELEASE-CLOSURE-007` — 2026-12-13)
- Guarded `parts[@]` iteration against Bash 3.2 `set -u` empty-array expansion inside `normalize_posix_abs` ([scripts/install.sh](./scripts/install.sh)) and verified GNU `mktemp` same-directory trailing-`XXXXXX` staging creation on WSL2 Ubuntu (`BSD mktemp` & Apple `/bin/bash 3.2` remain `NOT-TESTED` locally until CI execution).
- Strengthened `V-12` in [scripts/validate_package.py](./scripts/validate_package.py) to require `mktemp` staging in `scripts/install.sh` (updating `test_36`/`test_39` and adding `test_41` -> `41` validator unit tests in [scripts/test_validate_package.py](./scripts/test_validate_package.py)).
- Added `uname -a` logging to `macos-verify` in [.github/workflows/ci.yml](./.github/workflows/ci.yml) (`PyYAML 6.0.3` syntax check verified), grouped [docs/audit-history/README.md](./docs/audit-history/README.md) by release epoch with immutable snapshot banners, added [docs/audit-history/NEXT_RELEASE_CLOSURE_REPORT.md](./docs/audit-history/NEXT_RELEASE_CLOSURE_REPORT.md), reconciled [docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md), [README.md](./README.md), and [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md), and registered `94` files in [MANIFEST.md](./MANIFEST.md).

### Changed & Added (Phase 2 Pinning, CI Hardening, & Phase 3 Batch A Docs)
- Pinned `actions/checkout` (`v4.4.0`, `11d5960a326750d5838078e36cf38b85af677262`) and `actions/setup-python` (`v5.6.0`, `a26af69be951a213d495a4c3e4e4022e16d87065`) in [.github/workflows/ci.yml](./.github/workflows/ci.yml) and enforced fail-closed Apple `/bin/bash` `3.2` verification (`PATH="/bin:/usr/bin:$PATH"` + `RUNNING_WITH` assertion in [scripts/test_installer.sh](./scripts/test_installer.sh)).
- Added [docs/THREAT_MODEL.md](./docs/THREAT_MODEL.md), [SECURITY.md](./SECURITY.md) (GitHub Private Vulnerability Reporting scope), and [docs/RELEASE_PROCESS.md](./docs/RELEASE_PROCESS.md) (explicit release asset `SHA256SUMS.txt` integrity policy), updated cross-links and [MANIFEST.md](./MANIFEST.md) (`93` files), and pinned test results in [docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md).

### Changed & Cleaned (Phase 1 Repo Hygiene)
- Archived `30` historical audit, readiness, security, and test reports into [docs/audit-history/](./docs/audit-history/README.md) with immutable snapshot banners and updated relative links, keeping only core user-facing docs and catalogs at repository root.
- Consolidated duplicate limitations into [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md) and security posture into [docs/SECURITY_REVIEW.md](./docs/SECURITY_REVIEW.md), updated [experiments/reports/lifecycle-and-governance-overview.md](./experiments/reports/lifecycle-and-governance-overview.md) to reflect Linux runtime verification (`macOS` remains `UNTESTED`), pinned [docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md) as single source of truth, replaced [README.md](./README.md) retrieval headline with a 5-column breakdown table, added `V-14` README/VALIDATION_SUMMARY drift check (`test_40` -> `40` validator unit tests), removed stale placeholder creation from `scripts/test_validate_package.py`, and updated [MANIFEST.md](./MANIFEST.md) (`90` files).

### Added & Hardened (Pre-Phase-1 Baseline `729c56b`)
- Verified commit `8078a5c` GitHub Actions execution (`linux-verify` & `windows-verify` succeeded in Run `45964701145`).
- Closed Windows PS 5.1 dangling-symlink detection blind spots in `scripts/install.ps1` via `Get-PathObjectState` (`[System.IO.File]::GetAttributes` + `Get-Item -Force` + fail-closed error propagation) across ancestry, directory creation, staging, destination existence, promotion, backup collision, and cleanup (`39` Windows tests including `PS-DANGLING-DEST-SYMLINK`, `PS-DANGLING-ANCESTRY-LINK`, `PS-PARENT-JUNC`, `PS-REPARSE-SWAP-STAGING`, `PS-DEST-APPEARED-PROMOTE`).
- Upgraded `scripts/install.sh` new-file and backup staging to exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"` creation with `-f`/`! -L`/`! -s` validation (`SH-STAGING-FILE-COLLISION`, `SH-STAGING-SYMLINK-COLLISION`; `43` POSIX tests), added `"${BASH:-bash}"` & `mktemp`/`env` portability fixes in `scripts/test_installer.sh`, and added `macos-verify` to `.github/workflows/ci.yml` (`UNTESTED` on runner until pushed).
- Strengthened `scripts/validate_package.py` (`V-12`) against trailing inline `#` comment bypasses (`test_38`–`test_39`; `39` validator tests), added `POST_V1_0_2_*` plus Phase 3.2 deliverables (`PHASE_3_2_SECURITY_CLOSURE_REPORT.md`, `UPDATED_FINAL_SECURITY_REVIEW.md`, `UPDATED_FINAL_ENGINEERING_AUDIT.md`), updated `MANIFEST.md` (`88` files), and reconciled historical/final reports cleanly.

## [1.0.2] - 2026-11-27 (`8078a5c` — Post-Publication Remediation & Transaction Hardening)

### Changed & Fixed
- Hardened `scripts/install.ps1` with staged new-file creation (`PS-PARTIAL-NEW`), pre-replacement verified backup registration (`PS-PARTIAL-REPLACE`), collision-safe backup staging and verified cleanup error reporting (`PS-PARTIAL-BACKUP`, `PS-BACKUP-HASH`, `PS-CLEANUP-FAIL`, `PS-BACKUP-PROMOTE-FAIL`, `PS-CLEANUP-SILENT-FAIL`, `PS-STAGING-COLLISION`, `PS-REPARSE-SWAP`, `PS-DUP-RECOVERY`), and strict `MANIFEST.md` source parity (`PS-SOURCE-PARITY`), expanding `scripts/test_installer.ps1` to `34` isolated Windows tests.
- Hardened `scripts/install.sh` with staged `.tmp` new-file creation (`SH-PARTIAL-NEW-STAGE`), collision-safe `.tmp` backup staging and `set -e`-safe verified cleanup/recovery (`SH-PARTIAL-BACKUP`, `SH-BACKUP-HASH`, `SH-PARTIAL-REPLACE`, `SH-CLEANUP-FAIL`, `SH-BACKUP-PROMOTE-FAIL`, `SH-CLEANUP-SILENT-FAIL`, `SH-MID-BACKUP-COLLISION`, `SH-SYMLINK-SWAP`, `SH-DUP-RECOVERY`), and `SH-SOURCE-PARITY`, expanding `scripts/test_installer.sh` to `41` isolated POSIX tests.
- Strengthened `scripts/validate_package.py` (`V-12` comment-stripped structural & token enforcement plus duplicate manifest/privacy coverage; `37` unit tests in `scripts/test_validate_package.py`), hardened `.github/workflows/ci.yml` (`permissions: contents: read`, `timeout-minutes: 15`, PS 5.1 AST check, committed-tree `git diff --check`), updated `MANIFEST.md` (`80` files), and published `POST_PUBLICATION_*`, `FINAL_ENGINEERING_AUDIT.md`, and `FINAL_SECURITY_REVIEW.md`.

## [1.0.1] - 2026-11-26 / 2026-11-27 (Pre-Release Security, POSIX, & RC Hardening)

### Changed & Fixed
- Hardened `scripts/install.ps1` and `scripts/install.sh` with root-to-target reparse/symlink chain verification, centralized `finally`/`trap` recovery output, immediate tracking of newly created files prior to post-copy hash verification (`SEC-01`), single-quote escaping in emitted rollback commands (`SEC-02`), forward-slash UNC & backup-collision rejection (`FIN-02`), and fail-closed `map_tree` sentinel + manifest parity checks (`POSIX-01`–`POSIX-07`, `P461-02`).
- Upgraded `scripts/validate_package.py` Markdown parsing (balanced-parenthesis URLs, backslash escapes, tilde fences, HTML warnings, local workspace drive leak detection, expanded recursive-delete static checks, canonical manifest path validation `FIN-01`), expanded `scripts/test_validate_package.py` to `32` tests, `scripts/test_installer.ps1` to `23` isolated Windows tests, and added `scripts/test_installer.sh` (`30` isolated Linux WSL2 POSIX tests; macOS runtime remains `UNTESTED`).
- Reconciled documentation sizes (`4,334 B` combined always-on plugin rules), CLI flag casing (`-DryRun`/`-Mode`/`-Yes` vs `--dry-run`/`--mode`/`--yes`), sequential section numbering in `KNOWN_LIMITATIONS.md`, redacted path residue in `PHASE_3_IMPLEMENTATION_REPORT.md`, and completed Phase 3.1 through Final Release Candidate verification reports.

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
