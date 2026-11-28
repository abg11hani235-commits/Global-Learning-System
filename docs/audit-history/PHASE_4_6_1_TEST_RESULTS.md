> Historical snapshot at commit `3b71a56 (v1.0.0 closeout tests)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.6.1 — Consolidated Verification & Closeout Test Results

- **Date:** 2026-11-26
- **Phase 4.7 Clarification (2026-11-26):** Historical Phase 4.6.1 counts (`20 / 20`) are preserved below; subsequent Phase 4.7 updates (`27 / 27` on WSL2 Ubuntu; macOS runtime **`UNTESTED`**, Bash `3.2` static review only) are recorded in [PHASE_4_7_TEST_RESULTS.md](./PHASE_4_7_TEST_RESULTS.md).
- **Repository:** `<WORKSPACE_ROOT>` (`Global Learning System`, `63` manifest files post-closeout; `61` pre-closeout)
- **Overall Classification:** **`PASS`** (Windows + WSL2 Linux + Static Analysis + Privacy + Manifest) / **`UNTESTED`** (macOS runtime)

---

## 1. Platform & Environment Summary

| Axis | Verdict | Verified Runtime / Evidence | Scope Notes |
|---|---|---|---|
| **Windows 11 Pro** | **`PASS`** | PowerShell `5.1` (`16 / 16`), Python `3.12` (`31 / 31` + validator `errors=0, warnings=0`) | Runs in `$env:TEMP` disposable folders; never touches `<GEMINI_CONFIG>` |
| **Linux (WSL2 Ubuntu `26.04.1 LTS`)** | **`PASS`** | Kernel `6.18.58.1-microsoft-standard-WSL2 x86_64`, `GNU bash 5.3.9(1)-release`, `Python 3.14.4` (`20 / 20` in `test_installer.sh`) | Both `sha256sum` and `shasum` present at `/usr/bin/`; `shellcheck` absent |
| **macOS** | **`UNTESTED`** | `0` macOS hosts/VMs available | Bash `3.2.57`, BSD utilities, `/private/tmp`, and `T14`/`T15` shim path (`P461-01`) unverified at runtime |
| **Static Analysis** | **`PASS`** | `bash -n` on `install.sh` & `test_installer.sh`, `validate_package.py` (`V-01`–`V-13`), Python & PS AST, `0` CRLF | `shellcheck` unavailable on host/WSL2 |

---

## 2. Task 1 — Independent Command Exit-Code Diagnosis Matrix

| # | Independent Command Executed | Exit Code | Status | Purpose / Finding |
|---|---|---:|---|---|
| 1 | `python -B .\scripts\validate_package.py --root .` | `0` | **`PASS`** | Full package validator (`errors=0, warnings=0, info=1`) |
| 2 | `python -B .\scripts\test_validate_package.py` | `0` | **`PASS`** | `Ran 31 tests` -> `OK` |
| 3 | `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_installer.ps1` | `0` | **`PASS`** | `INSTALLER_TEST_SUMMARY: passed=16 failed=0 skipped=0` |
| 4 | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/install.sh` | `0` | **`PASS`** | Bash syntax clean; `0` CRLF bytes (`14,344` B) |
| 5 | `wsl -d Ubuntu -- bash -n /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **`PASS`** | Bash syntax clean; `0` CRLF bytes (`17,503` B) |
| 6 | `wsl -d Ubuntu -- bash /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | **`PASS`** | `POSIX_INSTALLER_TEST_SUMMARY: passed=20 failed=0` |
| 7 | `git status --short` | `0` | **`PASS`** | Cleanly reports local uncommitted working-tree state |
| 8 | `git diff --check` | `0` | **`PASS`** | Zero conflict markers or whitespace errors |
| 9 | `git diff --exit-code --quiet` | **`1`** | **Diagnosed Artifact** | Exits `1` whenever working tree differs from `HEAD` (`15` modified files) |
| 10 | `wsl -d Ubuntu -- which shellcheck` | **`1`** | **Diagnosed Env Gap** | `shellcheck` not installed in Ubuntu image |

---

## 3. Windows Regression Results

- **Installer Security Suite (`./scripts/test_installer.ps1`):** **`16 / 16` PASS (`exit=0`)**
  - `Path-01`..`Path-09` (`9` passed: junctions at target/parent/`plugins`/`skills`/dest-path, spaces, missing parents, traversal/root, `O'Brien_target` escaped rollback)
  - `Fail-01`..`Fail-07` (`7` passed: backup creation failure, backup hash mismatch, copy throw, replacement post-copy hash mismatch, multi-copy partial rollback preserving unknown files, interrupt `finally` recovery, new-file post-copy hash failure tracking)
- **Validator Unit Suite (`./scripts/test_validate_package.py`):** **`31 / 31` PASS (`exit=0`)** (`test_01`–`test_31`, `0` skipped)
- **Package Validator (`./scripts/validate_package.py --root .`):** **`PASS (`exit=0`)`** (`errors=0, warnings=0, info=1`)

---

## 4. Linux WSL2 POSIX Test Matrix (`./scripts/test_installer.sh`)

Executed inside WSL2 Ubuntu `26.04.1 LTS` (`GNU bash 5.3.9`) on an isolated temp repo copy (`/tmp/gls_posix_suite_*`): **`passed=20 failed=0` (`exit=0`)**.

| ID | Behavior Exercised | Assertion Strength | Linux WSL2 | macOS |
|---|---|---|---|---|
| `T01` | `--mode plugin` install | File checks across plugins + skills | **PASS** | **UNTESTED** |
| `T02` | `--mode skills-only` install | Skill layout + `! -e plugins` | **PASS** | **UNTESTED** |
| `T03` | `--dry-run` no writes | `! -e $T3` + `[DRY-RUN][NEW]` | **PASS** | **UNTESTED** |
| `T04` | Existing file backup + SHA-256 | Backup hash == orig; dest == src | **PASS** | **UNTESTED** |
| `T05` | Repeated identical skip | `[IDENTICAL][SKIP]` + backup count `== 1` | **PASS** | **UNTESTED** |
| `T06` | Protected files preserved (`--yes`) | Content byte-equality on all `3` files | **PASS** | **UNTESTED** |
| `T07` | Unknown custom file preserved | `MY_UNKNOWN_SKILL` intact | **PASS** | **UNTESTED** |
| `T08` | Spaces + missing parent dirs (`POSIX-01`) | File created under `.gemini/config` | **PASS** | **UNTESTED** |
| `T09` | `'` path + rollback `eval` (`POSIX-01`) | `eval` leaves `0` files | **PASS** | **UNTESTED** |
| `T10` | `5` symlink vectors (`target/parent/dir/file/dangling`) | Non-zero RC + empty sink + outside safe | **PASS** | **UNTESTED** |
| `T11` | `../escape`, `/`, `\n` path (`POSIX-06`) | Exit-code non-zero check (`P461-05`) | **PASS** | **UNTESTED** |
| `T12` | New-file mid-batch `cp` failure | Rollback `eval` leaves only `KEEP_PRE` | **PASS** | **UNTESTED** |
| `T13` | Replacement `cp` partial corruption (`POSIX-04`) | Rollback `eval` restores `MODIFIED_13` | **PASS** | **UNTESTED** |
| `T14` | Post-copy checksum mismatch (`POSIX-04`) | Rollback `eval` restores `MODIFIED_14` *(shim uses GNU `/usr/bin/sha256sum`: `P461-01`)* | **PASS** | **UNTESTED** |
| `T15` | Backup hash mismatch abort | Dest `MODIFIED_15` untouched *(same `P461-01` shim note)* | **PASS** | **UNTESTED** |
| `T16` | Pre-planted `.bak.*` symlink (`POSIX-04`) | Rejected + outside `DO_NOT_OVERWRITE` safe | **PASS** | **UNTESTED** |
| `T17` | Interactive `y\ny\n` & EOF (`POSIX-02`) | FD `3` separation verified (`[SKIPPED]` on EOF) | **PASS** | **UNTESTED** |
| `T18` | FIFO at destination (`POSIX-06`) | Rejected (`"not a regular file"`) without hang | **PASS** | **UNTESTED** |
| `T19` | `SIGTERM` during copy (`POSIX-07`) | Exit `143` + `FAILURE RECOVERY REPORT` + `rm -f` | **PASS** | **UNTESTED** |
| `T20` | `shasum` + `python3` fallbacks + `SIGINT` (`POSIX-07`) | Exit `0`/`0` + `SIGINT` exit `130` | **PASS** | **UNTESTED** |

---

## 5. Manifest, Privacy, & Git Status Summary

- **Pre-Closeout Manifest Audit:** `61` expected entries == `61` disk files (`0` duplicates, `0` missing, `0` unexpected).
- **Post-Closeout Manifest Audit:** `63` entries in `./MANIFEST.md` (including `PHASE_4_6_1_CLOSEOUT_REPORT.md` & `PHASE_4_6_1_TEST_RESULTS.md`), verified `0` errors / `0` warnings via `./scripts/validate_package.py --root .`.
- **Privacy & Absolute Path Audit:** `0` user-profile paths, `0` local workspace paths, `0` credentials/tokens, `12 / 12` `<GEMINI_CONFIG>` source hashes unchanged.
- **Git Status:** Uncommitted local changes only (`0` commits, `0` pushes, `0` history/remote mutations; `origin/main` unchanged at `3b71a56`).
