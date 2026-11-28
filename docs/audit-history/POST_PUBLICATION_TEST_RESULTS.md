> Historical snapshot at commit `0a18e49 / 8078a5c (post-v1.0.1 / v1.0.2)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Post-Publication Test Results (`GLS-POST-RELEASE-AUDIT-001` & `GLS-FINAL-DEFECT-CLOSURE-003`)

- **Date:** 2026-11-27
- **Reviewed Base Commit:** `0a18e49c1cbdedeadac409ab2155bcbd81f03d8a`
- **Status Legend:** `IMPLEMENTED`, `TESTED`, `VERIFIED`, `REPORTED`, `UNTESTED`, `ACCEPTED RISK`, `NOT EXECUTED`

---

## 1. Execution Matrix (Post-Final-Code-Change Runs)

| Test ID | Environment | Exact Command | Exit Code | Executed After Latest Code Change? | Status |
|---|---|---|---:|---|---|
| `WIN-PS-AST` | Windows 11 Pro (`PS 5.1`) | `[System.Management.Automation.Language.Parser]::ParseFile(...)` on `install.ps1` & `test_installer.ps1` | `0` | Yes | **`TESTED` / `VERIFIED`** (`0` syntax errors) |
| `WIN-PS-SUITE` | Windows 11 Pro (`PS 5.1`) | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\test_installer.ps1` | `0` | Yes | **`TESTED` / `VERIFIED`** (`34 / 34` PASS, `0` skipped) |
| `WIN-PY-UNIT` | Windows 11 Pro (`Python 3.12`) | `python.exe -B scripts\test_validate_package.py` | `0` | Yes | **`TESTED` / `VERIFIED`** (`37 / 37` PASS in `14.585s`) |
| `WIN-PY-VAL` | Windows 11 Pro (`Python 3.12`) | `python.exe -B scripts\validate_package.py --root .` | `0` | Yes | **`TESTED` / `VERIFIED`** (`80` files, `0` errors, `0` warnings) |
| `WSL-BASH-N-INST` | WSL2 `Ubuntu 26.04.1 LTS` (`Bash 5.3.9`) | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/install.sh` | `0` | Yes | **`TESTED` / `VERIFIED`** (`0` syntax errors, `0` CRLF) |
| `WSL-BASH-N-TEST` | WSL2 `Ubuntu 26.04.1 LTS` (`Bash 5.3.9`) | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | Yes | **`TESTED` / `VERIFIED`** (`0` syntax errors, `0` CRLF) |
| `WSL-POSIX-SUITE` | WSL2 `Ubuntu 26.04.1 LTS` (`Bash 5.3.9`) | `wsl -d Ubuntu -- bash /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | Yes | **`TESTED` / `VERIFIED`** (`41 / 41` PASS) |
| `WSL-PY-UNIT` | WSL2 `Ubuntu 26.04.1 LTS` (`Python 3.14.4`) | `wsl -d Ubuntu -- python3 -B /mnt/e/AOU/Skills/scripts/test_validate_package.py` | `0` | Yes | **`TESTED` / `VERIFIED`** (`37 / 37` PASS in `21.056s`) |
| `WSL-PY-VAL` | WSL2 `Ubuntu 26.04.1 LTS` (`Python 3.14.4`) | `wsl -d Ubuntu -- python3 -B /mnt/e/AOU/Skills/scripts/validate_package.py --root /mnt/e/AOU/Skills` | `0` | Yes | **`TESTED` / `VERIFIED`** (`80` files, `0` errors, `0` warnings) |
| `REPO-INTEGRITY` | Windows + Git | Manifest parity (`80`), CRLF (`0`), privacy/secret scan, `<GEMINI_CONFIG>` hashes, `git diff --check` | `0` | Yes | **`VERIFIED`** (`80/80` parity, `11/11` config hashes intact) |
| `MACOS-RUNTIME` | macOS (`N/A` — unavailable) | `N/A` | `N/A` | No | **`UNTESTED`** |
| `GH-ACTIONS-CI` | GitHub Runners | [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | `N/A` | No | **`NOT EXECUTED`** *(no push without approval)* |

---

## 2. New Adversarial Regression Tests Added Post-Publication (`27` New Tests)

- **PowerShell (`11` added -> `34` total in [scripts/test_installer.ps1](../../scripts/test_installer.ps1)):**
  - `PS-PARTIAL-NEW` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `PS-PARTIAL-REPLACE` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `PS-PARTIAL-BACKUP` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `PS-BACKUP-HASH` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `PS-SOURCE-PARITY` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `PS-CLEANUP-FAIL` (`IMPLEMENTED` / `TESTED` / `VERIFIED`) — verifies failed staging backup cleanup preserves the file, emits `FAILED CLEANUP_STAGING_BACKUP`, omits false `CLEANED_STAGING_BACKUP`, tracks only transaction-owned staging artifacts for recovery, and leaves unrelated files intact
  - `PS-BACKUP-PROMOTE-FAIL`, `PS-CLEANUP-SILENT-FAIL`, `PS-STAGING-COLLISION`, `PS-REPARSE-SWAP`, `PS-DUP-RECOVERY` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
- **POSIX (`11` added -> `41` total in [scripts/test_installer.sh](../../scripts/test_installer.sh)):**
  - `SH-PARTIAL-BACKUP` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `SH-BACKUP-HASH` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `SH-PARTIAL-REPLACE` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `SH-SOURCE-PARITY` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `SH-CLEANUP-FAIL` (`IMPLEMENTED` / `TESTED` / `VERIFIED`) — verifies failed `rm` on owned staging backup preserves the file, avoids `set -e` early abort before `FAILED CLEANUP_STAGING_BACKUP` / `FAILED BACKUP_CREATE`, omits false `CLEANED_STAGING_BACKUP`, registers cleanup recovery, and preserves unrelated files
  - `SH-PARTIAL-NEW-STAGE`, `SH-BACKUP-PROMOTE-FAIL`, `SH-CLEANUP-SILENT-FAIL`, `SH-MID-BACKUP-COLLISION`, `SH-SYMLINK-SWAP`, `SH-DUP-RECOVERY` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
- **Python Validator (`5` added -> `37` total in [scripts/test_validate_package.py](../../scripts/test_validate_package.py)):**
  - `test_33_unsafe_mkdir_p_in_posix_installer_rejected` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `test_34_missing_transaction_tracking_in_ps_installer_rejected` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)
  - `test_35_comment_only_v12_tokens_rejected_ps`, `test_36_comment_only_v12_tokens_rejected_sh`, `test_37_duplicate_manifest_entry_rejected` (`IMPLEMENTED` / `TESTED` / `VERIFIED`)

---

## 3. Observed Outputs

- **Windows:** `AST_ERRORS_INSTALL=0 AST_ERRORS_TEST=0`; `INSTALLER_TEST_SUMMARY: passed=34 failed=0 skipped=0` (`exit=0`); `test_validate_package.py`: `Ran 37 tests in 14.585s -> OK` (`exit=0`); `validate_package.py`: `[INFO] (V-13) .: Scanned 80 files (2 plugins, 5 skills); errors=0, warnings=0` (`exit=0`).
- **Linux WSL2:** `EXIT_WSL_BASH_N_INST=0`; `EXIT_WSL_BASH_N_TEST=0`; `POSIX_INSTALLER_TEST_SUMMARY: passed=41 failed=0` (`exit=0`); `test_validate_package.py`: `Ran 37 tests in 21.056s -> OK` (`exit=0`); `validate_package.py`: `[INFO] (V-13) .: Scanned 80 files (2 plugins, 5 skills); errors=0, warnings=0` (`exit=0`).
- **Total Isolated Automated Tests:** `34` (Windows PS) + `41` (WSL2 POSIX) + `37` (Python validator, verified on both Windows & WSL2) = **`112` distinct test cases PASS (`0` failed, `0` skipped)**; see also [FINAL_TEST_RESULTS.md](./FINAL_TEST_RESULTS.md#5-final-release-gate-update-2026-11-27--gls-final-engineering-completion-005).
- **macOS:** **`UNTESTED`** at runtime *(see [POST_V1_0_2_CI_VERIFICATION.md](./POST_V1_0_2_CI_VERIFICATION.md) for new `macos-verify` CI job awaiting push)*.
- **GitHub Actions CI (Historical Snapshot vs. `8078a5c`):** Row `GH-ACTIONS-CI` above reflects the pre-`8078a5c` snapshot before push. Commit `8078a5c` subsequently passed GitHub Actions `linux-verify` & `windows-verify` (Run `45964701145`); latest post-`8078a5c` local hardening (`116` tests = `34` PS + `43` POSIX + `39` Validator, `85` manifest files, including `macos-verify` workflow additions) is recorded in [POST_V1_0_2_TEST_RESULTS.md](./POST_V1_0_2_TEST_RESULTS.md).
