> Historical snapshot at commit `0a18e49 / 8078a5c (post-v1.0.1 / v1.0.2)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Post-Publication Security Review (`GLS-POST-RELEASE-AUDIT-001` & `GLS-FINAL-DEFECT-CLOSURE-003`)

- **Date:** 2026-11-27
- **Reviewed Base Commit:** `0a18e49c1cbdedeadac409ab2155bcbd81f03d8a`
- **Status Legend:** `IMPLEMENTED`, `TESTED`, `VERIFIED`, `REPORTED`, `UNTESTED`, `ACCEPTED RISK`, `NOT EXECUTED`

---

## 1. Security Controls Verified Post-Remediation

| Control Area | Implementation | Status | Evidence |
|---|---|---|---|
| **New-File Staging & Rollback (`install.ps1`)** | Copies to unique `$dest.tmp.<12-hex>`, tracks partial writes on `catch`, SHA-256 checks before `Move-Item`, swaps `$CreatedFiles` entry to `$dest` | **`IMPLEMENTED` / `TESTED` / `VERIFIED`** | `PS-PARTIAL-NEW`, `Fail-03`, `Fail-05`, `Fail-07` |
| **Pre-Replacement Backup Pair (`install.ps1`, `install.sh`)** | Registers verified backup-to-dest pair before `REPLACEMENT_STARTED`, tracks all 7 transaction states | **`IMPLEMENTED` / `TESTED` / `VERIFIED`** | `PS-PARTIAL-REPLACE`, `SH-PARTIAL-REPLACE`, `Fail-04`, `T13` |
| **Staging Backup Isolation & Cleanup Verification (`install.ps1`, `install.sh`)** | Stages to unique `.bak.<ts>.tmp.<id>`, verifies non-reparse/non-symlink and SHA-256 before `Move-Item`/`mv`, removes owned staging artifacts with post-delete absence check (`CLEANED_STAGING_BACKUP` only when removed), and preserves + tracks failures (`FAILED CLEANUP_STAGING_BACKUP`) without `set -e` abort or unowned deletion | **`IMPLEMENTED` / `TESTED` / `VERIFIED`** | `PS-PARTIAL-BACKUP`, `PS-BACKUP-HASH`, `PS-CLEANUP-FAIL`, `Fail-08`, `SH-PARTIAL-BACKUP`, `SH-BACKUP-HASH`, `SH-CLEANUP-FAIL`, `T16` |
| **Fail-Closed Source Enumeration (`install.ps1`, `install.sh`)** | Both installers parse `MANIFEST.md`, reject missing/extra/symlink/reparse/unreadable source objects after preflight | **`IMPLEMENTED` / `TESTED` / `VERIFIED`** | `PS-SOURCE-PARITY`, `SH-SOURCE-PARITY`, `T28`–`T30` |
| **Static Contract Enforcement (`validate_package.py`)** | `V-12` strips installer comments, verifies required structural constructs & contract tokens, and blocks `mkdir -p`, `Invoke-Expression`, recursive deletes | **`IMPLEMENTED` / `TESTED` / `VERIFIED`** | `test_29`, `test_33`–`test_36` |
| **CI Least-Privilege & Tree Hygiene ([.github/workflows/ci.yml](../../.github/workflows/ci.yml))** | Declares top-level `permissions: contents: read`, `timeout-minutes: 15`, PS 5.1 AST check, and `git diff --check 4b825dc642cb6eb9a060e54bf8d69288fbee4904 HEAD` | **`IMPLEMENTED` / `NOT EXECUTED`** *(on GitHub runners)* | Static workflow inspection + `validate_package.py` (`V-09`/`V-10`) |
| **Shell/OS TOCTOU Window** | Both installers re-check path chains before every write, but shell `cp`/`mv`/`mkdir` cannot hold kernel `O_NOFOLLOW` directory FDs across steps | **`ACCEPTED RISK`** | Documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md) & [FINAL_KNOWN_LIMITATIONS.md](./FINAL_KNOWN_LIMITATIONS.md) |
| **macOS Runtime & Bash 3.2** | Pure-POSIX `install.sh` avoids GNU-only flags and guards Bash 3.2 empty arrays statically | **`UNTESTED`** *(runtime)* / **`VERIFIED`** *(static)* | Zero macOS host available |

---

## 2. Post-v1.0.2 Addendum (`2026-11-27` — `GLS-POST-V1.0.2-...-006`)

- Commit `8078a5c` (`v1.0.2`) was pushed to `origin/main` and verified in GitHub Actions Run `45964701145` (`linux-verify` & `windows-verify` `success`). Local post-`8078a5c` updates switched `install.sh` to exclusive `mktemp` staging, hardened `V-12` against inline trailing comments (`test_38`–`test_39`), added `macos-verify` to `.github/workflows/ci.yml` (awaiting push), and are documented in [POST_V1_0_2_SECURITY_REVIEW.md](./POST_V1_0_2_SECURITY_REVIEW.md).
