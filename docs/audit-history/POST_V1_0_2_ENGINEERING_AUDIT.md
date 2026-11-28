> Historical snapshot at commit `8078a5c / 729c56b (v1.0.2 + baseline)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Post-v1.0.2 Engineering Audit (`GLS-POST-V1.0.2-INDEPENDENT-VERIFICATION-AND-CLOSURE-006`)

- **Date:** 2026-11-27
- **Published Baseline Verified:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58` (`origin/main`, parent `0a18e49c1cbdedeadac409ab2155bcbd81f03d8a`)
- **Working State:** Local post-`8078a5c` hardening changes kept uncommitted awaiting maintainer review and push authorization
- **Evidence Labels:** `IMPLEMENTED`, `SOURCE-VERIFIED`, `STATICALLY-REVIEWED`, `RUNTIME-TESTED`, `CI-VERIFIED`, `NOT-TESTED`, `ACCEPTED-RISK`

---

## 1. Executive Summary

An independent audit of published commit `8078a5ce9dc11acf55b6347cf3080649dd8bde58` verified both the GitHub state (`linux-verify` and `windows-verify` succeeded cleanly in Actions Run `45964701145`) and all installer/validator subsystems. Five concrete engineering gaps were discovered and closed locally:

1. Avoidable pre-check-then-copy staging races in [scripts/install.sh](../../scripts/install.sh) (`${dest}.tmp.$$.${RANDOM:-0}` / `${backup_path}.tmp.$$.${RANDOM:-0}` replaced with exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"` + `-f`/`! -L`/`! -s` validation + pre-copy ownership tracking).
2. Inline comment bypass gap in [scripts/validate_package.py](../../scripts/validate_package.py) `V-12` (`_strip_installer_comments` now strips trailing inline `#` comments outside quotes and `${...}` expansions, plus statement-anchored structural regexes).
3. Broken-symlink staging collision blind spot (`L410`) in [scripts/install.ps1](../../scripts/install.ps1) and stale test header comment in [scripts/test_installer.ps1](../../scripts/test_installer.ps1).
4. Missing `macos-verify` workflow job in [.github/workflows/ci.yml](../../.github/workflows/ci.yml) and `env`/`mktemp`/`${BASH:-bash}` portability fixes in [scripts/test_installer.sh](../../scripts/test_installer.sh) so Apple `/bin/bash` `3.2` runs `shasum` and `mktemp` shims reliably.
5. Stale "unpushed / CI not executed" wording across historical reports after `8078a5c` was published.

---

## 2. Findings Table

| Finding ID | Severity | Affected File | Root Cause | Fix | Regression Test | Actual Verification Evidence | Remaining Limitation |
|---|---|---|---|---|---|---|---|
| **`PV2-01`** | `MEDIUM` | [scripts/install.sh](../../scripts/install.sh) | Pre-check (`[[ -e ... ]]`) followed by `cp` left an avoidable user-space staging race before exclusive creation | `IMPLEMENTED`: Switched new-file and backup staging to portable `mktemp "${prefix}.tmp.$$.XXXXXX"`, verified `-f && ! -L && ! -s`, and registered ownership before `cp` | `SH-STAGING-FILE-COLLISION`, `SH-STAGING-SYMLINK-COLLISION`, `SH-PARTIAL-NEW-STAGE`, `T19`–`T20` | `RUNTIME-TESTED` on WSL2 Ubuntu (`POSIX_INSTALLER_TEST_SUMMARY: passed=43 failed=0`, `exit=0`); `SOURCE-VERIFIED` | Residual kernel check-to-write race after `mktemp` (`ACCEPTED-RISK`); macOS BSD `mktemp` `NOT-TESTED` |
| **`PV2-02`** | `MEDIUM` | [scripts/validate_package.py](../../scripts/validate_package.py) | `_strip_installer_comments` only skipped full-line `#` comments, allowing inline `noop # ...` comments to satisfy `V-12` | `IMPLEMENTED`: Character scanner strips block/full-line/trailing `#` comments outside quotes & `${...}`, plus anchored structural regexes | `test_38_inline_comment_v12_tokens_rejected_ps`, `test_39_inline_comment_v12_tokens_rejected_sh` | `RUNTIME-TESTED` (`Ran 39 tests` PASS on Windows & WSL2, `exit=0`); `SOURCE-VERIFIED` | Static `V-12` cannot prove runtime transaction safety; runtime suites required |
| **`PV2-03`** | `LOW` | [scripts/install.ps1](../../scripts/install.ps1), [scripts/test_installer.ps1](../../scripts/test_installer.ps1) | `L410` relied only on `Test-Path` (which can return `$false` on dangling symlinks); test header still cited outdated `8`/`6` counts | `IMPLEMENTED`: Combined `Get-Item -LiteralPath ... -Force` + `Test-Path` at `L410`; updated test header to `34` tests | `Path-05`, `PS-STAGING-COLLISION`, `PS-REPARSE-SWAP` | `RUNTIME-TESTED` (`INSTALLER_TEST_SUMMARY: passed=34 failed=0 skipped=0`, `exit=0`); `SOURCE-VERIFIED` | Privileges required for Windows file symlinks (`ACCEPTED-RISK`) |
| **`PV2-04`** | `LOW` | [.github/workflows/ci.yml](../../.github/workflows/ci.yml), [scripts/test_installer.sh](../../scripts/test_installer.sh) | No `macos-verify` job existed in CI; `T20`/`T27` minimal `PATH` omitted `mktemp`/`env` (breaking `#!/usr/bin/env bash` shims on macOS where `/usr/bin/shasum` exists), and `run_install` didn't pin `"${BASH:-bash}"` | `IMPLEMENTED`: Added `macos-verify` (`runs-on: macos-latest`, `/bin/bash`, Python `3.12`); added `mktemp`/`env` to `T20`/`T27` and used `"${BASH:-bash}"` | `T20`, `T27`, `SH-DUP-RECOVERY` on WSL2; workflow check via `validate_package.py` | `STATICALLY-REVIEWED` for macOS; `RUNTIME-TESTED` on WSL2 (`43 / 43`); `macos-verify` CI runner `NOT-TESTED` until pushed | Actual macOS runner execution `NOT-TESTED` until commit/push |
| **`PV2-05`** | `LOW` | Docs & Reports | `9` existing reports still contained pre-`8078a5c` "uncommitted / CI not executed" statements | `IMPLEMENTED`: Added dated `GLS-POST-V1.0.2-...-006` addenda preserving historical snapshots and synchronized counts (`116` tests, `85` files) | `validate_package.py` (`V-01`–`V-13`) | `RUNTIME-TESTED` (`Scanned 85 files; errors=0, warnings=0`, `exit=0`) | Historical sections intentionally retain their original baseline dates |

---

## 3. Release Decision

**`APPROVED WITH DOCUMENTED LIMITATIONS`** — Local fixes close every actionable defect discovered on `8078a5c`; prior CI (`linux-verify`, `windows-verify` on `8078a5c`) is `CI-VERIFIED`, post-fix Windows & WSL2 suites (`116 / 116` tests) are `RUNTIME-TESTED`, and `macos-verify` execution remains `NOT-TESTED` pending maintainer push authorization.
