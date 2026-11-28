> Historical snapshot at commit `3b71a56 (v1.0.0 test log)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.7 — Test Results & Evidence Log

- **Date:** 2026-11-26
- **Baseline Comparison:** Phase 4.6.1 reported `20 / 20` WSL2 POSIX tests, `16 / 16` Windows installer tests, `31 / 31` validator unit tests, `63` manifest files, and `macOS UNTESTED`. Phase 4.7 expands the POSIX suite to **`27 / 27` PASS** (adding portable `shasum` coverage and `7` new negative/regression tests) and updates manifest tracking to **`66` files** (`0` errors, `0` warnings).

---

## 1. Environment Details

| Environment | Observed OS / Kernel | Shell / Interpreter | Key Utilities |
|---|---|---|---|
| **Windows Host** | Microsoft Windows 11 Pro (`10.0.26300 N/A Build 26300`) | PowerShell `5.1`, Python `3.12` (`Python312\python.exe`) | `git`, PowerShell AST & `Get-FileHash` |
| **Linux WSL2** | `Ubuntu 26.04.1 LTS` (`Linux 6.18.58.1-microsoft-standard-WSL2 x86_64`) | `GNU bash 5.3.9(1)-release`, `Python 3.14.4` | `/usr/bin/sha256sum`, `/usr/bin/shasum`, `/usr/bin/cp`, `mktemp`, `stat` (`shellcheck` absent) |
| **macOS** | **Unavailable (`0` hosts/VMs)** | **UNTESTED** | **UNTESTED** |

---

## 2. Independent Verification Command Matrix

| # | Platform | Command | Exit Code | Result |
|---|---|---|---:|---|
| 1 | Windows | `python.exe -B scripts\validate_package.py --root .` | `0` | **PASS** (`66` files, `2` plugins, `5` skills, `errors=0, warnings=0, info=1`) |
| 2 | Windows | `python.exe -B scripts\test_validate_package.py` | `0` | **PASS** (`31 / 31` tests in `7.148s`) |
| 3 | Windows | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\test_installer.ps1` | `0` | **PASS** (`passed=16 failed=0 skipped=0`) |
| 4 | WSL2 Linux | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/install.sh` | `0` | **PASS** (`0` syntax errors, `0` CRLF bytes) |
| 5 | WSL2 Linux | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **PASS** (`0` syntax errors, `0` CRLF bytes) |
| 6 | WSL2 Linux | `wsl -d Ubuntu -- bash /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **PASS** (`POSIX_INSTALLER_TEST_SUMMARY: passed=27 failed=0`) |
| 7 | Windows / Git | `git status --short` / `git diff --check` | `0` / `0` | **PASS** (`15` modified tracked, `10` untracked, `0` whitespace/conflict errors) |
| 8 | Windows / Audit | Manifest parity & privacy regex scan | `0` | **PASS** (`66` manifest == `66` disk, `0` missing, `0` unexpected, `0` privacy hits) |
| 9 | macOS | `N/A` (No macOS environment) | `N/A` | **UNTESTED** (static Bash `3.2` review only) |

---

## 3. POSIX Suite Coverage Matrix (`T01`–`T27`)

| ID | Behavior / Security Property | Result (WSL2 Ubuntu) | macOS Status |
|---|---|---|---|
| `T01` | Successful `--mode plugin` install | **PASS** | **UNTESTED** |
| `T02` | Successful `--mode skills-only` install | **PASS** | **UNTESTED** |
| `T03` | `--dry-run` zero writes | **PASS** | **UNTESTED** |
| `T04` | Existing file backup + portable SHA-256 verification (`P461-01`) | **PASS** | **UNTESTED** |
| `T05` | Repeated install skips identical files without extra backups | **PASS** | **UNTESTED** |
| `T06` | Protected personal files preserved byte-for-byte with `--yes` | **PASS** | **UNTESTED** |
| `T07` | Unknown custom files preserved untouched | **PASS** | **UNTESTED** |
| `T08` | Paths with spaces + missing parent directories (`POSIX-01`) | **PASS** | **UNTESTED** |
| `T09` | Single-quote path + executable `eval` rollback (`POSIX-01`) | **PASS** | **UNTESTED** |
| `T10` | `5` symlink vectors rejected (target, parent, dir, file, dangling) | **PASS** | **UNTESTED** |
| `T11` | Traversal `..`, `/`, and `\n` rejected with explicit errors (`P461-05`) | **PASS** | **UNTESTED** |
| `T12` | New-file mid-batch `cp` failure rollback preserves pre-existing files | **PASS** | **UNTESTED** |
| `T13` | Replacement `cp` failure rollback restores backup (`POSIX-04`) | **PASS** | **UNTESTED** |
| `T14` | Post-copy checksum mismatch restores backup (portable shim, `P461-01`) | **PASS** | **UNTESTED** |
| `T15` | Backup hash mismatch aborts cleanly (portable shim, `P461-01`) | **PASS** | **UNTESTED** |
| `T16` | Pre-planted `.bak.*` symlink rejected without overwriting outside file | **PASS** | **UNTESTED** |
| `T17` | Interactive `y`/`y` & EOF `[y/N]` prompts without hijacking `map_tree` | **PASS** | **UNTESTED** |
| `T18` | Special file (FIFO) rejected safely without hanging | **PASS** | **UNTESTED** |
| `T19` | `SIGTERM` trap (`exit=143`) + recovery report | **PASS** | **UNTESTED** |
| `T20` | `shasum` & Python `hashlib` fallbacks + `SIGINT` trap (`exit=130`) | **PASS** | **UNTESTED** |
| `T21` | New-file post-copy checksum mismatch rollback (`P461-05`) | **PASS** | **UNTESTED** |
| `T22` | New-file partial `cp` failure rollback (`P461-05`) | **PASS** | **UNTESTED** |
| `T23` | Empty `HOME=""` without `--target-dir` exits `2` (`P461-05`) | **PASS** | **UNTESTED** |
| `T24` | Directory at destination file path `-d "$dest"` rejected (`P461-05`) | **PASS** | **UNTESTED** |
| `T25` | `BACKUP_CREATE` `cp` failure aborts safely (`P461-05`) | **PASS** | **UNTESTED** |
| `T26` | Malformed digest & checksum command failure fail closed (`P461-01`) | **PASS** | **UNTESTED** |
| `T27` | `shasum -a 256` shim path with `sha256sum` hidden (`P461-01`) | **PASS** | **UNTESTED** |

---

## 4. Final Observed Run Evidence

- **WSL2 Ubuntu (`26.04.1 LTS`):** `POSIX_INSTALLER_TEST_SUMMARY: passed=27 failed=0` (`exit=0`); `bash -n` on `install.sh` and `test_installer.sh` exited `0`.
- **Windows (`PowerShell 5.1` + `Python 3.12`):** `INSTALLER_TEST_SUMMARY: passed=16 failed=0 skipped=0` (`exit=0`); `test_validate_package.py` `Ran 31 tests in 7.148s -> OK` (`exit=0`); `validate_package.py` `[INFO] (V-13) .: Scanned 66 files (2 plugins, 5 skills); errors=0, warnings=0` (`exit=0`).
- **Disposable Mutation Checks (`M1`–`M7`):** All `7` targeted negative/security tests failed (`rc=1`) when their respective guards were disabled in a temporary `/tmp` copy.
- **macOS:** **`UNTESTED`** (`0` runs; no macOS environment available).
