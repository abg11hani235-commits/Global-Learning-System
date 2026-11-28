> Historical snapshot at commit `3b71a56 (v1.0.0 adversarial tests)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.7.1 — Adversarial Audit Test Results

- **Date:** 2026-11-27
- **Overall Classification:** **`PASS`** (Windows `16 / 16`, Validator `31 / 31`, Package `68` files `0` errors / `0` warnings, WSL2 Linux `30 / 30`; **macOS `UNTESTED`**; Phase 5 **NOT** authorized).

---

## 1. Pre-Fix `P461-02` Adversarial Reproduction (Baseline Phase 4.7 `install.sh`)

Executed against disposable `/tmp/gls_p46102_adv_*` copies in WSL2 `Ubuntu 26.04.1 LTS` (`UID=1000`):

- `SCENARIO_A` (Python producer crash `exit 1`): `RC=0, files_created=0` *(silent empty install)*
- `SCENARIO_B` (Partial producer stream + `exit 1`): `RC=1` only due to second loop mismatch *(first stream truncation silently ignored)*
- `SCENARIO_C` (`chmod 000` on source subdir after preflight): `RC=0, files_created=7` *(silently skipped `SKILL.md`)*
- `SCENARIO_D` (Source file deleted between preflight and `map_tree`): `RC=0, files_created=7` *(silently omitted deleted file)*
- `SCENARIO_E` (Malformed no-NUL producer output): `RC=0, files_created=0` *(silently ignored)*

---

## 2. Post-Remediation Independent Regression Results

| # | Platform | Command | Exit Code | Observed Result |
|---|---|---|---:|---|
| 1 | Windows | `python.exe -B scripts\validate_package.py --root .` | `0` | **PASS** (`Scanned 68 files (2 plugins, 5 skills); errors=0, warnings=0, info=1`) |
| 2 | Windows | `python.exe -B scripts\test_validate_package.py` | `0` | **PASS** (`Ran 31 tests in 8.243s -> OK`) |
| 3 | Windows | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\test_installer.ps1` | `0` | **PASS** (`INSTALLER_TEST_SUMMARY: passed=16 failed=0 skipped=0`) |
| 4 | WSL2 Linux | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/install.sh` | `0` | **PASS** (`0` syntax errors, `0` CRLF bytes) |
| 5 | WSL2 Linux | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **PASS** (`0` syntax errors, `0` CRLF bytes) |
| 6 | WSL2 Linux | `wsl -d Ubuntu -- bash /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **PASS** (`POSIX_INSTALLER_TEST_SUMMARY: passed=30 failed=0`) |
| 7 | Windows / Audit | Manifest parity & privacy scan | `0` | **PASS** (`68` manifest == `68` disk, `0` missing, `0` unexpected, `0` privacy hits) |
| 8 | macOS | `N/A` (No macOS host/VM available) | `N/A` | **`UNTESTED`** |

---

## 3. Observed Post-Edit Summary

- **POSIX Suite (`T01`–`T30`):** All `30` tests passed in WSL2 `Ubuntu 26.04.1 LTS` (`GNU bash 5.3.9`), including new adversarial `map_tree` tests `T28` (producer crash, malformed no-NUL stream, partial stream rollback), `T29` (TOCTOU source removal), and `T30` (`chmod 000` unreadable subdir).
- **Windows Regression (`16 / 16` + `31 / 31` + `68`-file validator):** All passed cleanly (`exit=0`).
- **macOS:** Explicitly **`UNTESTED`** at runtime.
