# Security Review (Canonical Consolidated Summary)

This document consolidates the security posture previously spread across multiple historical review files (archived under [audit-history/README.md](./audit-history/README.md)). See [THREAT_MODEL.md](./THREAT_MODEL.md) for memory-poisoning vectors, [SECURITY.md](../SECURITY.md) for supported versions and vulnerability reporting, [RELEASE_PROCESS.md](./RELEASE_PROCESS.md) for release asset checksums, [VALIDATION_SUMMARY.md](./VALIDATION_SUMMARY.md) for commit-pinned test counts, and [KNOWN_LIMITATIONS.md](../KNOWN_LIMITATIONS.md) for architectural caveats.

## 1. Security Control Posture

| Control Surface | Mechanism | Location | Notes & Boundaries |
|---|---|---|---|
| **Argument & Environment Validation** | Rejects unknown flags, invalid modes, unset `USERPROFILE`/`HOME`, root/UNC paths, `..` traversal, and control characters | [install.ps1](../scripts/install.ps1), [install.sh](../scripts/install.sh) | Verified on Windows (`PS 5.1`) and Linux (`WSL2 Ubuntu`); macOS runtime **`UNTESTED`** |
| **Root-to-Target Reparse & Symlink Chain Inspection** | `Get-PathObjectState` combines `Test-Path`, Win32 `[System.IO.File]::GetAttributes` (`ReparsePoint`/`Directory`), and `Get-Item -Force -ErrorAction Stop` (fail-closed); POSIX walks `/` to destination rejecting `-L` and verifying `pwd -P` | [install.ps1](../scripts/install.ps1), [install.sh](../scripts/install.sh) | Privileged Windows `mklink` file symlinks gated by host elevation (`PARTIALLY TESTED` via unprivileged dangling NTFS junctions) |
| **Exclusive Staging, Pre-Replacement Backup & Atomic Promotion** | Unique staging paths and exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"` + `-f && ! -L && ! -s`; SHA-256 verification before/after backup & copy; `Move-Item`/`mv` promotion | [install.ps1](../scripts/install.ps1), [install.sh](../scripts/install.sh) | Reduces staging race window; kernel `O_NOFOLLOW` FD atomicity remains out of scope (`ACCEPTED RISK`) |
| **Ownership-Gated Cleanup & Failure-Safe Rollback** | Centralized `finally` / `trap EXIT/INT/TERM` emits single-file recovery commands, removes only confirmed run-owned non-reparse staging artifacts, logs `CLEANED_STAGING_BACKUP` only on confirmed absence | [install.ps1](../scripts/install.ps1), [install.sh](../scripts/install.sh) | Never deletes pre-existing files, unknown files, protected files, or parent directories |
| **Personal File Protection** | `learning_index.md`, `learning_history.md`, and `project_profiles.md` are never auto-overwritten on conflict (even with `-Yes` / `--yes`) | [install.ps1](../scripts/install.ps1), [install.sh](../scripts/install.sh) | Protects user-curated memory and history |
| **Static Package & Privacy Validator (`V-01`–`V-13`)** | Strictly read-only checks for manifest parity, JSON/frontmatter, `< 24 KB` `AGENTS.md`, relative Markdown links (`file://` and root escape blocked), 8-column history schema, PII/secrets/`.bak*`/`.env` leaks, reparse-safe walking, and comment-stripped `V-12` installer contracts | [validate_package.py](../scripts/validate_package.py) | Complements—does not replace—runtime installer tests |
| **CI Workflow Security** | Top-level `permissions: contents: read` and `timeout-minutes: 15` | [ci.yml](../.github/workflows/ci.yml) | Remote CI status tracked per commit in [VALIDATION_SUMMARY.md](./VALIDATION_SUMMARY.md) |

## 2. Accepted Risks

1. **User-Space TOCTOU Window (`ACCEPTED RISK`):** Shell and PowerShell 5.1 installers cannot hold kernel `O_NOFOLLOW`/`openat2` directory file descriptors across check and write primitives; assumes no hostile concurrent actor with write access inside `<GEMINI_CONFIG>` or the checked-out repository.
2. **Same-Volume Promotion Scope (`ACCEPTED RISK`):** `Move-Item` / `mv` promotions apply to single-volume directory swaps rather than cross-filesystem or power-loss ACID transactions.
3. **Host Privilege & Unexecuted Runtime Boundaries (`UNTESTED` / `PARTIALLY TESTED`):** macOS Bash `3.2` runtime execution and unprivileged Windows `mklink` file symlinks remain documented in [KNOWN_LIMITATIONS.md](../KNOWN_LIMITATIONS.md).
