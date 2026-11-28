> Historical snapshot at commit `8078a5c / 729c56b (v1.0.2 + baseline)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Post-v1.0.2 Security Review (`GLS-POST-V1.0.2-INDEPENDENT-VERIFICATION-AND-CLOSURE-006`)

- **Date:** 2026-11-27
- **Published Baseline Reviewed:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58` (`origin/main`)
- **Evidence Labels:** `IMPLEMENTED`, `SOURCE-VERIFIED`, `STATICALLY-REVIEWED`, `RUNTIME-TESTED`, `CI-VERIFIED`, `NOT-TESTED`, `ACCEPTED-RISK`

---

## 1. Security Architecture & Findings Table

| Finding ID | Severity | Affected File | Root Cause | Fix | Regression Test | Actual Verification Evidence | Remaining Limitation |
|---|---|---|---|---|---|---|---|
| **`PV2-01`** | `MEDIUM` | [scripts/install.sh](../../scripts/install.sh) | Check-then-`cp` staging left avoidable race between existence probe and file creation | `mktemp "${prefix}.tmp.$$.XXXXXX"` (`O_CREAT\|O_EXCL`), `assert_containment`, `-f && ! -L && ! -s` verification, immediate ownership registration | `SH-STAGING-FILE-COLLISION`, `SH-STAGING-SYMLINK-COLLISION`, `SH-PARTIAL-NEW-STAGE` | `RUNTIME-TESTED` (`43 / 43` WSL2 PASS); `SOURCE-VERIFIED` | Post-`mktemp` shell `cp`/`mv` TOCTOU (`ACCEPTED-RISK`) |
| **`PV2-02`** | `MEDIUM` | [scripts/validate_package.py](../../scripts/validate_package.py) | Single-line `#` filter in `V-12` permitted trailing `#` comments on dummy statements to satisfy tokens | Quote/brace-aware comment stripper + line-anchored structural regexes (`function ...`, `trap on_exit EXIT`) | `test_35`–`test_39` in [scripts/test_validate_package.py](../../scripts/test_validate_package.py) | `RUNTIME-TESTED` (`39 / 39` Win & WSL2 PASS); `SOURCE-VERIFIED` | Structural check only; does not replace runtime tests |
| **`PV2-03`** | `LOW` | [scripts/install.ps1](../../scripts/install.ps1) | `L410` new-file staging collision checked `Test-Path` only, potentially missing dangling symlinks | Combined `$null -ne (Get-Item -LiteralPath ... -Force)` + `Test-Path` | `Path-05`, `PS-STAGING-COLLISION`, `PS-REPARSE-SWAP` | `RUNTIME-TESTED` (`34 / 34` Win PASS); `SOURCE-VERIFIED` | Windows file symlinks require elevated privileges (`ACCEPTED-RISK`) |
| **`PV2-04`** | `LOW` | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | No macOS workflow job verified Apple Bash `3.2` and BSD `mktemp`/`shasum` at runtime | Added `macos-verify` with `permissions: contents: read`, `timeout-minutes: 15`, explicit `/bin/bash` invocations | `T20`, `T27` (with `mktemp` & `env`), `SH-STAGING-*` | `STATICALLY-REVIEWED` locally; remote runner `NOT-TESTED` | Awaits maintainer push to execute `macos-verify` |

---

## 2. Invariant Verification Summary

- **PowerShell Lifecycle ([scripts/install.ps1](../../scripts/install.ps1)):** Every staging artifact (`$stagePath` and `$bakStagePath`) is verified `SOURCE-VERIFIED` and `RUNTIME-TESTED` (`34 / 34` PASS, `CI-VERIFIED` on `8078a5c` prior to `L410` tweak) to either: (1) promote via `Move-Item` and swap `$CreatedFiles` to `$dest` (or promote verified `.bak`), (2) cleanly remove via `Invoke-SafeStagingCleanup` with post-delete `Test-Path` proof before `CLEANED_STAGING_BACKUP`, or (3) remain preserved on disk and appear once via `Add-TrackedCreatedFile` in `Write-TransactionAndRecoveryReport` (`FAILED CLEANUP_STAGING_BACKUP`).
- **Bash Lifecycle ([scripts/install.sh](../../scripts/install.sh)):** Both new-file and backup staging use exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"`, verify containment and emptiness (`! -s`), avoid `set -e` truncation via `cleanup_staging_backup ... || true`, deduplicate recovery via `add_created_file`, and preserve symlinks/directories untouched (`SOURCE-VERIFIED`, `RUNTIME-TESTED` on Linux WSL2 `43 / 43`; `STATICALLY-REVIEWED` / `NOT-TESTED` on macOS).
- **Privacy & Integrity:** `0` secrets, credentials, `.bak*`, `.env`, DB dumps, or private absolute paths (`V-09`/`V-10`, `RUNTIME-TESTED`); `11 / 11` `<GEMINI_CONFIG>` hashes intact; untouched sibling workspace unmodified.
