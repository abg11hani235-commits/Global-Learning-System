> Historical snapshot at commit `3b71a56 (v1.0.0 remediation)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.7 — Final Remediation & Installer Security Report

- **Date:** 2026-11-26
- **Scope:** Controlled remediation of Phase 4.6.1 findings (`P461-01`–`P461-06`), security review of [scripts/install.sh](../../scripts/install.sh), regression suite expansion in [scripts/test_installer.sh](../../scripts/test_installer.sh), and documentation/manifest synchronization without touching `<GEMINI_CONFIG>`, the sibling folder, or Git history/remotes.
- **Status:** **PASS** (Windows & Linux WSL2 Ubuntu runtime verified; macOS runtime **`UNTESTED`**; Phase 5 **NOT** authorized).
- **Phase 4.7.1 Update (2026-11-27):** Adversarial audit [PHASE_4_7_1_ADVERSARIAL_AUDIT.md](./PHASE_4_7_1_ADVERSARIAL_AUDIT.md) reproduced silent truncation/exit-`0` under `P461-02` (`map_tree` process substitution + `os.walk` error suppression + post-preflight file removal), promoted `P461-02` to **FIXED** via `P:`/`DONE`/`ERR:` sentinel verification and manifest set parity in [scripts/install.sh](../../scripts/install.sh), and expanded [scripts/test_installer.sh](../../scripts/test_installer.sh) to `30 / 30` PASS (`T28`–`T30`). Historical Phase 4.7 counts (`27 / 27`) below are preserved unchanged.

---

## 1. Original Findings & Disposition (`P461-01`–`P461-06`)

| ID | Original Severity | Disposition | Technical Justification | Regression Coverage |
|---|---|---|---|---|
| **`P461-01`** | `LOW` | **FIXED** | Replaced hardcoded `/usr/bin/sha256sum` calls and shims in [scripts/test_installer.sh](../../scripts/test_installer.sh) with dynamic `REAL_SHA256SUM` / `REAL_SHASUM` / `REAL_CP` resolution, `portable_sha256()`, dual `sha256sum` + `shasum` shims in `T14`/`T15`/`T21`, malformed-digest + checksum-failure detection (`T26`), and a `shasum -a 256`-only shim test with `sha256sum` hidden from `PATH` (`T27`). Zero GNU dependencies exist in production [scripts/install.sh](../../scripts/install.sh). | `T04`, `T14`, `T15`, `T20`, `T21`, `T26`, `T27` |
| **`P461-02`** | `LOW` | **ACCEPTED / DOCUMENTED** | `map_tree` ([scripts/install.sh](../../scripts/install.sh#L464-L486)) uses `3< <(...)` so FD `0` remains free for interactive `read -r -p` (`POSIX-02`) while avoiding GNU `sort -z` (`POSIX-03`). Bash `3.2` lacks `wait $!` on process substitutions, so an inner walk failure would not directly propagate its exit status. Mitigated because pre-flight `validate_package.py` already walked `$REPO_ROOT` (`safe_walk_repo`) and verified both plugins and all `5` skills immediately prior to `map_tree`. Avoiding temp-file/array complexity preserves Bash `3.2` simplicity. | Pre-flight `V-03`/`V-04`/`V-11` + `T01`–`T27` |
| **`P461-03`** | `INFO` | **ACCEPTED / DOCUMENTED** | `cp "$dest" "$backup_path"` ([scripts/install.sh](../../scripts/install.sh#L428)) intentionally omits `-p`: packaged targets are configuration/markdown files rather than executables, backup integrity is SHA-256 verified (`L434`), and omitting `-p` prevents cross-platform ACL/xattr/ownership warnings on heterogeneous mounts. | `T04`, `T14`, `T15` |
| **`P461-04`** | `INFO` | **FIXED** | In `T20` ([scripts/test_installer.sh](../../scripts/test_installer.sh)), `T20A` previously skipped `shasum` silently when `shasum` was absent. Added explicit `[INFO]` skip notices in `T20A` and `T27` whenever `shasum` is absent from `PATH`. On WSL2 Ubuntu `/usr/bin/shasum` is present, so both `T20A` and `T27` executed at runtime. | `T20`, `T27` |
| **`P461-05`** | `LOW` | **FIXED** | Closed all five negative-test gaps: strengthened `T11` to assert exact error strings (`"Unsafe path traversal"`, `"Unsafe target directory rejected"`, `"Unsafe control character"`) and `"FAILURE RECOVERY REPORT"`; added `T21` (new-file post-copy checksum mismatch), `T22` (new-file partial `cp` failure), `T23` (`HOME=""` `UNRESOLVED_PATH` exit `2`), `T24` (directory at destination file path `-d "$dest"`), and `T25` (`BACKUP_CREATE` failure). | `T11`, `T21`–`T25` |
| **`P461-06`** | `LOW` | **FIXED** | Synchronized platform classification across [README.md](../../README.md), [docs/VALIDATION_SUMMARY.md](../../docs/VALIDATION_SUMMARY.md), [docs/INSTALLATION.md](../../docs/INSTALLATION.md), [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md), and added dated Phase 4.7 clarifications to [PHASE_4_6_POSIX_VERIFICATION_REPORT.md](./PHASE_4_6_POSIX_VERIFICATION_REPORT.md), [PHASE_4_6_TEST_RESULTS.md](./PHASE_4_6_TEST_RESULTS.md), [PHASE_4_6_1_CLOSEOUT_REPORT.md](./PHASE_4_6_1_CLOSEOUT_REPORT.md), and [PHASE_4_6_1_TEST_RESULTS.md](./PHASE_4_6_1_TEST_RESULTS.md). | Doc cross-audit + `validate_package.py` (`V-06`) |

---

## 2. Changes Made & Files Modified

- **Test Suite ([scripts/test_installer.sh](../../scripts/test_installer.sh)):**
  - Added `portable_sha256()` helper and dynamic binary discovery (`REAL_SHA256SUM`, `REAL_SHASUM`, `REAL_CP`) (`P461-01`).
  - Replaced `/usr/bin/sha256sum` and `/bin/cp` hardcoded paths across `T04`, `T12`–`T15`, `T19`–`T20` with portable dual-shim support.
  - Strengthened `T11` assertions and added `T21`–`T27` (`27` tests total; LF line endings preserved).
- **Documentation Synchronized (`P461-06`):**
  - Updated [README.md](../../README.md), [docs/VALIDATION_SUMMARY.md](../../docs/VALIDATION_SUMMARY.md), [docs/INSTALLATION.md](../../docs/INSTALLATION.md), and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md) so Windows and Linux WSL2 Ubuntu are marked runtime-verified while macOS runtime and macOS Bash `3.2` compatibility are explicitly marked **`UNTESTED`** / static review only.
  - Preserved historical Phase 4.6 / 4.6.1 counts intact while adding dated Phase 4.7 clarifications.
- **Manifest & Deliverables:**
  - Added [PHASE_4_7_REMEDIATION_REPORT.md](./PHASE_4_7_REMEDIATION_REPORT.md), [PHASE_4_7_TEST_RESULTS.md](./PHASE_4_7_TEST_RESULTS.md), and [PHASE_4_7_RELEASE_READINESS.md](./PHASE_4_7_RELEASE_READINESS.md) to [MANIFEST.md](../../MANIFEST.md) (`66` files total).
- **Production Installer ([scripts/install.sh](../../scripts/install.sh)):** No defects found in Phase 4.7 review; file remains unchanged from Phase 4.6 (`495` lines, LF).

---

## 3. Complete Security Review of `scripts/install.sh` (Task E)

| Security Property | Mechanism in `scripts/install.sh` | Verification / Evidence |
|---|---|---|
| **Path normalization & control chars** | `normalize_posix_abs` (`L108-L140`) rejects `\n`/`\r`, non-absolute paths, `..`, and root `/` | Runtime: `T11` (`exit=2`/`1`, explicit errors) |
| **`HOME=""` safety** | Lines `241-248` reject unset/empty `HOME` with `UNRESOLVED_PATH: HOME is unset` (`exit=2`) | Runtime: `T23` (`exit=2`) |
| **Symlink-chain rejection** | `assert_no_symlink_chain` (`L143-L192`) checks `-L` on every `/` component + `cd && pwd -P` physical parity; re-invoked before every write (`L327`, `L340`, `L427`) | Runtime: `T10` (target, parent, intermediate dir, dest file, dangling symlink) |
| **Canonical containment** | `assert_containment` (`L194-L203`) verifies destination & backup paths remain inside `$RESOLVED_TARGET` | Runtime: `T01`–`T27` + static review |
| **File type validation** | Rejects `-L "$dest"` (`L363`), `-d "$dest"` (`L368`), and `! -f "$dest"` (`L373`) | Runtime: `T10`, `T18` (FIFO), `T24` (dir) |
| **Backup collision & symlink guard** | Lines `420-425` fail closed if `[[ -e "$backup_path" \|\| -L "$backup_path" ]]` | Runtime: `T16` (pre-planted `.bak.*` symlink) |
| **Backup creation & hash check** | `cp "$dest" "$backup_path"` checked for non-zero exit (`L428-L433`) and SHA-256 parity (`L434-L439`) | Runtime: `T04`, `T15`, `T25` |
| **Partial copy & post-copy hash** | New-file `cp` (`L341-L356`) and replace `cp` (`L442-L457`) record rollback state even on failed `cp` or hash mismatch | Runtime: `T12`, `T13`, `T14`, `T21`, `T22`, `T27` |
| **Checksum validation** | `sha256_file` (`L291-L308`) strips `\` prefix, validates 64-hex regex, and inherits `set -o pipefail` failure | Runtime: `T20`, `T26`, `T27` |
| **Rollback quoting & scope** | `print_transaction_report` (`L49-L87`) escapes `'` (`'\''`) and never emits recursive deletes | Runtime: `T09`, `T12`–`T14`, `T21`, `T22`, `T27` |
| **Signal handling** | `trap` on `EXIT`, `INT` (`130`), `TERM` (`143`) (`L89-L105`) | Runtime: `T19` (`143`), `T20` (`130`) |
| **Protected & unknown files** | `PROTECTED_FILES` preserved byte-for-byte even with `--yes` (`L387-L391`); unknown files untouched; identical files skipped | Runtime: `T05`, `T06`, `T07` |
| **Temp dir cleanup** | `install.sh` creates no temp dirs; `test_installer.sh` uses `mktemp -d` under physical `$BASE_TMP` with `trap cleanup EXIT` (`L12-L20`) | Static + runtime verified |
| **Python >= 3.8 check** | Lines `269-282` require Python `>= 3.8` before running `validate_package.py` | Runtime (`Python 3.14.4` WSL2) |
| **macOS Bash 3.2 compatibility** | No `sort -z`, no `realpath`/`readlink -f`, empty arrays guarded under `set -u` (`L53`, `L71`, `L216`) | **Static review only (`UNTESTED` at runtime)** |

---

## 4. Disposable Mutation Verification (Task B Requirement 7)

In a disposable `/tmp/gls_mut_*` copy of the repository (leaving the real repo untouched), disabling each protection individually caused the corresponding test to **FAIL** (`exit=1`):

- `M1_T11_newline`: disabled `\n`/`\r` check -> `T11` **FAIL** (`rc=1`)
- `M2_T21_new_hash`: disabled new-file post-copy hash check -> `T21` **FAIL** (`rc=1`)
- `M3_T22_partial_cp`: disabled partial `CREATED_FILES` tracking -> `T22` **FAIL** (`rc=1`)
- `M4_T23_home_unset`: disabled empty `HOME` check -> `T23` **FAIL** (`rc=1`)
- `M5_T24_dir_dest`: disabled `-d "$dest"` check -> `T24` **FAIL** (`rc=1`)
- `M6_T25_bak_create`: masked backup `cp` error -> `T25` **FAIL** (`rc=1`)
- `M7_T26_malformed_hex`: disabled 64-hex digest validation -> `T26` **FAIL** (`rc=1`)
