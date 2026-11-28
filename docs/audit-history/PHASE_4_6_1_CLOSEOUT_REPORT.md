> Historical snapshot at commit `3b71a56 (v1.0.0 closeout)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.6.1 — Verification Closeout & Final Audit Report

- **Date:** 2026-11-26
- **Scope:** Independent diagnosis of Phase 4.6 exit code `1`, adversarial audit of [scripts/install.sh](../../scripts/install.sh) (`POSIX-01`–`POSIX-07`) and all `20` tests in [scripts/test_installer.sh](../../scripts/test_installer.sh), manifest & privacy verification, Windows & WSL2 Linux regressions, and macOS compatibility risk assessment.
- **Overall Classification:** **`PASS`** *(Phase 4.6.1 Verification Closeout criteria satisfied; **Linux WSL2 PASS (`20/20`)**, **Windows PASS (`16/16` + `31/31`)**, **macOS `UNTESTED`**, Phase 5 / release publication **NOT** authorized)*
- **Phase 4.7 Clarification (2026-11-26):** Historical Phase 4.6.1 results (`20 / 20` on WSL2 Ubuntu) are preserved below. Phase 4.7 subsequently resolved `P461-01`, `P461-04`, `P461-05`, and `P461-06`, raising the WSL2 POSIX suite to `27 / 27` PASS; macOS runtime remains **`UNTESTED`** (macOS Bash `3.2` compatibility is static review only). See [PHASE_4_7_REMEDIATION_REPORT.md](./PHASE_4_7_REMEDIATION_REPORT.md) and [PHASE_4_7_RELEASE_READINESS.md](./PHASE_4_7_RELEASE_READINESS.md).

---

## 1. Executive Summary

All Phase 4.6.1 verification objectives succeeded independently with zero modifications to existing Phase 4.6 code, `<GEMINI_CONFIG>`, or Git history:

1. **Exit Code `1` Diagnosed (`Task 1`):** Every actual test suite (`validate_package.py`, `test_validate_package.py`, `test_installer.ps1`, `bash -n`, WSL2 `test_installer.sh`, `git status --short`, `git diff --check`) exits `0` independently. Non-zero exit code `1` occurs only on diagnostic inspection commands: `git diff --exit-code --quiet` (exits `1` whenever working-tree modifications exist across the `15` modified tracked files) and `which shellcheck` in WSL2 Ubuntu (exits `1` because `shellcheck` is not installed), as well as any zero-match `grep`/`rg` privacy invocation inside a combined shell sequence.
2. **POSIX Installer Audit (`Task 2`):** [scripts/install.sh](../../scripts/install.sh) (`495` lines, LF line endings, `0` CRLF) correctly resolves `POSIX-01`–`POSIX-07` (`mkdir_safe` component traversal, FD `3` `map_tree` separation from user stdin, portable Python NUL-delimited walk instead of GNU `sort -z`, replacement/new-file rollback tracking, pre-backup symlink/existence guard, FIFO rejection, newline/CR check, `SIGTERM`/`SIGINT` exit codes `143`/`130`). Remaining static/cross-platform caveats are logged (`P461-02`, `P461-03`).
3. **20-Test POSIX Suite Audit (`Task 3`):** Every test `T01`–`T20` runs against an isolated repository copy inside disposable `TMP_ROOT` (`mktemp -d`), cleans up only `$TMP_ROOT`, and passes on WSL2 Ubuntu (`20 / 20`, `exit=0`). Identified `P461-01` (`LOW`: `T14`/`T15` shims hardcode `/usr/bin/sha256sum`, which does not exist on macOS) and minor negative-test gaps (`P461-05`).
4. **Manifest, Privacy & Windows Regression (`Tasks 4–5`):** All `61` pre-closeout files matched [MANIFEST.md](../../MANIFEST.md) `1:1` (`0` duplicates/missing/unexpected), privacy/secret/personal-path scan found `0` leaks, `<GEMINI_CONFIG>` baseline matched `12 / 12` SHA-256 hashes, Windows suites passed (`16 / 16` installer, `31 / 31` validator unit), and adding these two Phase 4.6.1 closeout deliverables updates [MANIFEST.md](../../MANIFEST.md) cleanly to `63` files (`errors=0, warnings=0`).

---

## 2. Task 1 — Diagnosis of Phase 4.6 Exit Code `1`

Each verification command was separated and executed independently to isolate the source of exit code `1` (see [PHASE_4_6_1_TEST_RESULTS.md](./PHASE_4_6_1_TEST_RESULTS.md) for the complete command table):

| Command | Independent Exit Code | Category | Root Cause Explanation |
|---|---:|---|---|
| `python -B .\scripts\validate_package.py --root .` | `0` | Validation | Passes (`errors=0, warnings=0, info=1`). |
| `python -B .\scripts\test_validate_package.py` | `0` | Unit Suite | All `31` isolated tests pass. |
| `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_installer.ps1` | `0` | Windows Installer | All `16` isolated tests pass. |
| `wsl -d Ubuntu -- bash -n ...` (`install.sh`, `test_installer.sh`) | `0` | Static Syntax | Zero Bash syntax errors; `0` CRLF bytes. |
| `wsl -d Ubuntu -- bash .../scripts/test_installer.sh` | `0` | Linux Runtime | All `20 / 20` tests pass cleanly. |
| `git status --short` & `git diff --check` | `0` | Git Working Tree | Zero whitespace/conflict markers (`0` errors). |
| `git diff --exit-code --quiet` | **`1`** | **Git Diff Inspection** | **Exits `1` by design whenever uncommitted changes exist (`15` modified tracked files pending future commit).** |
| `wsl -d Ubuntu -- which shellcheck` | **`1`** | **Environment / Tooling** | **`shellcheck` is not installed in the WSL2 Ubuntu image (`command not found` / exit `1`).** |

**Diagnosis:** There is **no** hidden validation failure, installer bug, or test failure. A combined script checking `git diff --exit-code`, probing `shellcheck`, or running a zero-match `grep`/`rg` privacy check without ignoring exit `1` propagates `$LASTEXITCODE = 1` as the final shell status even when every test suite exits `0`.

---

## 3. Task 2 & Task 3 — POSIX Installer & 20-Test Audit Findings

### 3.1 Verification of `POSIX-01` through `POSIX-07` in `scripts/install.sh`
- **`POSIX-01` (`mkdir_safe` L205–L239):** Walks `/` down to `$dir_path`, checks `[[ -L "$curr" ]]`, creates missing directories component-by-component with `mkdir "$curr"`, and re-runs `assert_no_symlink_chain "$dir_path" 1`.
- **`POSIX-02` (`map_tree` L464–L486 & L401–L403):** Reads NUL-delimited paths on FD `3` (`read -r -d '' -u 3 f ... 3< <(...)`) so `read -r -p` reads user stdin on FD `0` and gracefully defaults EOF to `[N]` (`|| reply=""`).
- **`POSIX-03` (`map_tree` L470–L484):** Replaces GNU-only `find ... -print0 | sort -z` with `$PYTHON_BIN` `os.walk(base, followlinks=False)` sorted lexicographically and written NUL-terminated.
- **`POSIX-04` (`process_file` L341–L356, L420–L461):** Tracks `$dest` in `CREATED_FILES` immediately on `cp` creation (and even if partial `cp` fails after creating `$dest`), rejects pre-existing or symlinked backup paths (`[[ -e "$backup_path" || -L "$backup_path" ]]`), verifies backup integrity with `sha256_file`, and records `BACKUP_DESTS`/`BACKUP_SRCS` before exiting on replacement failure or checksum mismatch.
- **`POSIX-05` (`Bash 3.2 set -u` L212–L218, L53–L85):** Initializes empty arrays with `=()` and guards `"${segs[@]}"` (`${#segs[@]} -gt 0`), `"${OP_LOG[@]}"` (`${#OP_LOG[@]} -eq 0`), and uses C-style `for ((i=...))` in `print_transaction_report` to prevent unbound-variable aborts in Bash `3.2`–`4.3`.
- **`POSIX-06` (`L110–L113, L160–L164, L373–L377`):** Rejects `\n`/`\r` control chars in `normalize_posix_abs`, non-directory parents in `assert_no_symlink_chain`, and non-regular files (FIFOs/sockets/devices) via `[[ ! -f "$dest" ]]`.
- **`POSIX-07` (`L94–L101, L269–L308`):** Discovers Python `>= 3.8`, sets explicit `FAIL_REASON` on pre-flight validator failure, strips optional GNU leading `\` on `sha256sum` output and validates 64-hex format, and maps `INT` -> `130`, `TERM` -> `143`.

### 3.2 Audit Findings (`P461-01`–`P461-06`)

| ID | Severity | Component | Finding & Impact |
|---|---|---|---|
| **`P461-01`** | `LOW` | `./scripts/test_installer.sh:258,287` ([test_installer.sh](../../scripts/test_installer.sh)) | `SHIM14/sha256sum` and `SHIM15/sha256sum` fallback via hardcoded `exec /usr/bin/sha256sum "$@"`. Works on Linux, **but will fail on macOS** where `/usr/bin/sha256sum` does not exist (macOS uses `shasum -a 256`). |
| **`P461-02`** | `LOW` | `./scripts/install.sh:467-485` | Process substitution `3< <(...)` does not propagate an inner Python walk exit code under `set -euo pipefail` (Bash `3.2` lacks `wait $!` for process substitutions). Mitigated by pre-flight `validate_package.py` reading `$REPO_ROOT`. |
| **`P461-03`** | `INFO` | `./scripts/install.sh:428` | `cp "$dest" "$backup_path"` without `-p` preserves contents (SHA-256 verified) but resets file permissions/mtime on macOS/Linux backups (acceptable for config files; minor if backing up executable scripts). |
| **`P461-04`** | `INFO` | `./scripts/test_installer.sh:395-406` | In `T20`, if `shasum` is absent from `PATH`, `RC20A=0` skips verifying the `shasum` fallback branch without marking `T20A` skipped. On WSL2 Ubuntu `/usr/bin/shasum` is present, so `T20A` genuinely executed. |
| **`P461-05`** | `LOW` | `./scripts/test_installer.sh` | Negative-test coverage gaps: `T11` asserts exit code only (not error text); no dedicated test exercises **new-file** post-copy checksum mismatch (`install.sh:351-356`), partial `cp` failure leaving a file (`342-344`), `HOME=""` (`UNRESOLVED_PATH`), directory-at-destination (`-d "$dest"`), or `BACKUP_CREATE` failure. |
| **`P461-06`** | `LOW` | `./README.md`, `./docs/VALIDATION_SUMMARY.md`, `./docs/INSTALLATION.md`, `./KNOWN_LIMITATIONS.md` | After Phase 4.6 verified `install.sh` (`20 / 20`) on WSL2 Linux, these summary docs still state `install.sh` is broadly `UNTESTED` at POSIX runtime (rather than `Linux WSL2 PASS (20/20); macOS runtime UNTESTED`). Deferred so unrelated files were not touched during closeout. |

### 3.3 Per-Test Audit (`T01`–`T20`) Summary
All `20` tests execute inside isolated `mktemp -d` directories (`REPO_COPY` copy with `.git` removed; `trap cleanup EXIT` removes only `$TMP_ROOT`):
- **State/Hash/Content Assertions (`19 / 20` tests):** `T01`–`T03` (layout & zero-write dry-run), `T04`–`T05` (SHA-256 backup parity & idempotent skip count `1`), `T06`–`T07` (protected & unknown content preserved), `T08`–`T09` (spaces + single quotes with live `eval` rollback yielding `0` files), `T10` (5 symlink scenarios + untouched sink/outside file), `T12`–`T16` (copy failure, replacement corruption + `eval` restore, post-copy & backup hash failures, pre-planted backup symlink rejection), `T17` (interactive `y/y` + `/dev/null` `[SKIPPED]`), `T18` (FIFO `"not a regular file"`), `T19`–`T20` (`SIGTERM` exit `143`, `shasum` + `python3` fallbacks, `SIGINT` exit `130`).
- **Exit-Code-Only Assertion (`1 / 20` tests):** `T11` checks non-zero exit codes across `../escape`, `/`, and `/tmp/bad\npath` (`P461-05`).

---

## 4. Task 4 & Task 5 — Manifest, Privacy, and Regression Summary

- **Manifest Justification (`61` -> `63` files):** All `61` Phase 4.6 files matched `./MANIFEST.md` `1:1` (`0` duplicates, `0` missing, `0` unexpected) prior to report creation. Adding `PHASE_4_6_1_CLOSEOUT_REPORT.md` and `PHASE_4_6_1_TEST_RESULTS.md` to `./MANIFEST.md` (`63` files) documents the mandatory closeout deliverables inside the package cleanly without triggering `V-02` warnings.
- **Privacy & Secret Scan:** Automated regex scan across all text files (`0` hits for Windows user-profile paths, Unix home paths, local workspace drive paths, API keys, tokens, or PEM headers) and `validate_package.py` (`V-09`/`V-10`, `0` errors).
- **Source & Working-Tree Integrity:** `<GEMINI_CONFIG>` baseline matched `12 / 12` SHA-256 hashes (`0` mismatches); `git status --short` shows all local edits preserved (`15` modified tracked files + `7` untracked Phase 3.1/4.6/4.6.1 files), zero commits/pushes executed, sibling empty folder untouched.

---

## 5. Task 6 — macOS Compatibility Classification (`UNTESTED`)

macOS runtime remains **`UNTESTED`** (zero macOS host/VM/runner available). Static risk summary for Bash `3.2.57` and macOS BSD utilities:
- **Mitigated Statically in `install.sh`:** Removed GNU `sort -z` (`POSIX-03`), protected empty arrays under `set -u` (`POSIX-05`), uses `shasum -a 256` / `python3 hashlib` fallback when `sha256sum` is absent, avoids `realpath`/`readlink -f`, and `test_installer.sh` resolves `/private/tmp` (`POSIX-08`).
- **Remaining Risks Before macOS Sign-Off:**
  1. `test_installer.sh` `T14`/`T15` shims hardcode `/usr/bin/sha256sum` (`P461-01`).
  2. Real macOS BSD `cp`, `mkdir`, `ls -ld`, `date`, `pwd -P` under `/Users/<name>/.gemini/config`, `/private/tmp`, and Apple Silicon/Intel `/bin/bash` (`3.2.57`) `read -r -d '' -u 3` behavior are **unverified at runtime**.
  3. Caller documentation must reflect `/tmp -> /private/tmp` fail-closed behavior (`POSIX-08`).

### Commands for Future macOS Verification Run
```bash
bash --version
bash -n ./scripts/install.sh && bash -n ./scripts/test_installer.sh
python3 ./scripts/validate_package.py --root .
python3 ./scripts/test_validate_package.py
bash ./scripts/test_installer.sh
bash ./scripts/install.sh --dry-run --mode plugin --target-dir "/private/tmp/gls_mac_dryrun"
```
*(Update `T14`/`T15` shims in `./scripts/test_installer.sh` before running `test_installer.sh` on macOS so they fall back to `shasum -a 256` when `/usr/bin/sha256sum` is absent.)*

---

## 6. Final Git Status & Stop Gate

- **Git Status:** Uncommitted local changes only (`M`: `15` files including `MANIFEST.md`; `??`: `PHASE_3_1_HARDENING_REPORT.md`, `PHASE_4_6_POSIX_VERIFICATION_REPORT.md`, `PHASE_4_6_TEST_RESULTS.md`, `PHASE_4_6_1_CLOSEOUT_REPORT.md`, `PHASE_4_6_1_TEST_RESULTS.md`, `scripts/test_installer.ps1`, `scripts/test_installer.sh`). `origin/main` remains at `3b71a56`.
- **Stop Gate:** Phase 4.7 and Phase 5 are **NOT** started; zero commits or pushes have been run. Waiting for explicit user review and authorization.
