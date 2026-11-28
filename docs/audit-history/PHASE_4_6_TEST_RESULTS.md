> Historical snapshot at commit `pre-3b71a56 (v1.0.0 POSIX tests)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.6 — POSIX & Cross-Platform Test Results

- **Date:** 2026-11-26
- **Phase 4.7 Clarification (2026-11-26):** Historical Phase 4.6 counts (`20 / 20`) are preserved below; current Phase 4.7 results (`27 / 27` on WSL2 Ubuntu; macOS runtime **`UNTESTED`**) are recorded in [PHASE_4_7_TEST_RESULTS.md](./PHASE_4_7_TEST_RESULTS.md).
- **Verdict Summary:**
  - **LINUX:** **PASS** (`20 / 20` post-remediation in WSL2 Ubuntu `26.04.1 LTS`; baseline was `11 / 16` with `5` failures)
  - **MACOS:** **UNTESTED** (No macOS environment available)
  - **WINDOWS REGRESSION:** **PASS** (`16 / 16` installer tests + `31 / 31` validator unit tests + `0` package validator errors)
  - **STATIC ANALYSIS:** **PASS** (`bash -n` exit `0` on `install.sh` and `test_installer.sh`; validator `V-12` exit `0`)

---

## 1. Baseline Linux Runtime Run (Pre-Remediation)

Executed unmodified `scripts/install.sh` inside WSL2 Ubuntu `26.04.1 LTS` (`GNU bash 5.3.9(1)-release`) against isolated `/tmp/gls_posix_baseline_*` directories:

- **Result:** `passed=11, failed=5` (`exit=1`)
- **Passing Baseline Checks (`11`):**
  - `T01`: Successful plugin installation
  - `T02`: Successful skills-only installation
  - `T03`: Dry-run creates no files
  - `T04`: Existing file backup and SHA-256 verification
  - `T05`: Repeated installation skips identical files without extra backups
  - `T06`: Protected personal files preserved byte-for-byte even with `--yes`
  - `T07`: Unknown existing files preserved untouched
  - `T10`: Symlink rejection (target, parent, intermediate, destination file)
  - `T11`: Path traversal and root target rejected
  - `T12`: Rollback after simulated new-file copy failure preserves pre-existing files
  - `T16`: SIGTERM interrupt triggers trap and prints recovery instructions
- **Confirmed Baseline Failures (`5`):**
  - `T08` (`rc=1`): Paths containing spaces failed (`mkdir: No such file or directory` in `mkdir_safe` when target parents did not exist -> `POSIX-01`)
  - `T09` (`rc=1`): Paths containing single quotes failed (`mkdir: No such file or directory` in `mkdir_safe` -> `POSIX-01`)
  - `T13` (`rc=1`): Replacement copy failure left `CORRUPTED_PARTIAL` with empty rollback output (`rb13=""` -> `POSIX-04`)
  - `T14` (`rc=1`): Test shim intercepted backup hash too broadly, exercising backup verification failure (`FAILED BACKUP_VERIFY`); fixed in [scripts/test_installer.sh](../../scripts/test_installer.sh) (`T14` post-copy mismatch vs `T15` backup hash mismatch)
  - `T15` (`rc=1`): Interactive `y\ny\n` prompt failed because `map_tree` bound FD `0` to `find` (`POSIX-02`)

---

## 2. Post-Remediation Linux Runtime Suite (`scripts/test_installer.sh`)

Executed in WSL2 `Ubuntu 26.04.1 LTS` (`Linux 6.18.58.1-microsoft-standard-WSL2 x86_64`, `GNU bash 5.3.9(1)-release`) inside isolated `/tmp/gls_posix_suite_*` directories. Final summary: **`passed=20 failed=0` (`exit=0`)**. See [PHASE_4_6_POSIX_VERIFICATION_REPORT.md](./PHASE_4_6_POSIX_VERIFICATION_REPORT.md) for finding details.

| Test ID | Scenario Covered | Platform Result (Linux WSL2) | macOS Result |
|---|---|---|---|
| `T01` | Successful installation (`--mode plugin`) | **PASS** | **UNTESTED** |
| `T02` | Successful installation (`--mode skills-only`) | **PASS** | **UNTESTED** |
| `T03` | Dry-run creates no files | **PASS** | **UNTESTED** |
| `T04` | Existing file backup + SHA-256 verification | **PASS** | **UNTESTED** |
| `T05` | Repeated installation skips identical files | **PASS** | **UNTESTED** |
| `T06` | Protected personal files preserved (`--yes`) | **PASS** | **UNTESTED** |
| `T07` | Unknown existing files preserved untouched | **PASS** | **UNTESTED** |
| `T08` | Paths with spaces + missing parent dirs (`POSIX-01`) | **PASS** | **UNTESTED** |
| `T09` | Paths with single quotes + executable rollback (`POSIX-01`) | **PASS** | **UNTESTED** |
| `T10` | Symlink rejection (target, parent, intermediate, file, dangling) | **PASS** | **UNTESTED** |
| `T11` | Path traversal, root `/`, and control chars (`POSIX-06`) | **PASS** | **UNTESTED** |
| `T12` | Rollback after simulated new-file copy failure | **PASS** | **UNTESTED** |
| `T13` | Rollback after replacement copy failure (`POSIX-04`) | **PASS** | **UNTESTED** |
| `T14` | Rollback after post-copy checksum mismatch (`POSIX-04`) | **PASS** | **UNTESTED** |
| `T15` | Backup hash mismatch aborts safely | **PASS** | **UNTESTED** |
| `T16` | Pre-planted backup symlink rejected safely (`POSIX-04`) | **PASS** | **UNTESTED** |
| `T17` | Interactive `y`/`y` & EOF `[y/N]` prompts (`POSIX-02`) | **PASS** | **UNTESTED** |
| `T18` | Special file (FIFO) destination rejected (`POSIX-06`) | **PASS** | **UNTESTED** |
| `T19` | `SIGTERM` trap (`exit=143`) + recovery report (`POSIX-07`) | **PASS** | **UNTESTED** |
| `T20` | `shasum`/`python3` SHA-256 fallbacks + `SIGINT` (`exit=130`) | **PASS** | **UNTESTED** |

---

## 3. Windows & Package Validator Regression Checks

Executed on Windows 11 Pro (`Python 3.12` + `powershell.exe` 5.1):

- [scripts/validate_package.py](../../scripts/validate_package.py) (`--root .`): **PASS** — `Scanned 61 files (2 plugins, 5 skills); errors=0, warnings=0, info=1` (`exit=0`)
- [scripts/test_validate_package.py](../../scripts/test_validate_package.py): **PASS** — `Ran 31 tests in 6.885s` -> `OK` (`exit=0`)
- [scripts/test_installer.ps1](../../scripts/test_installer.ps1): **PASS** — `passed=16 failed=0 skipped=0` (`exit=0`)
- `bash -n scripts/install.sh` & `bash -n scripts/test_installer.sh`: **PASS** (`exit=0` on both)
