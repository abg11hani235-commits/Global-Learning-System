> Historical snapshot at commit `pre-3b71a56 (v1.0.0 local hardening)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 3.1 Security Hardening & Verification Report

- **Date:** 2026-11-26
- **Scope:** Local-only security hardening of `E:\` repository packaging (`install.ps1`, `install.sh`, `validate_package.py`, test suites, and documentation). Zero Git commits, zero pushes, zero modifications to `<GEMINI_CONFIG>` or the untouched sibling folder.
- **Status Classification Legend:** `IMPLEMENTED`, `TESTED`, `PARTIALLY TESTED`, `UNTESTED`

---

## 1. Findings & Root Causes Fixed

1. **PowerShell Nearest-Ancestor-Only Reparse Check (`scripts/install.ps1`):**
   - **Root Cause:** `Resolve-SafeTargetDir` previously walked upward to only the nearest existing ancestor (`$probe`) and did not recheck intermediate directories (`plugins/`, `skills/`) or existing destination files immediately before writing.
   - **Fix (`IMPLEMENTED` & `TESTED`):** Added `Assert-NoReparseChain` (inspects every existing component from filesystem root down to target/parent, failing closed on inspection failure or `ReparsePoint`), `Assert-CanonicalContainment`, component-by-component `Ensure-SafeDirectory`, UNC/`\\`-prefix rejection, and pre-write destination file `ReparsePoint`/type inspection.
2. **POSIX Single-Point Symlink Check (`scripts/install.sh`):**
   - **Root Cause:** Previously checked `[[ -L ]]` only on `$TARGET_DIR` and `$dest` without full component traversal or macOS-compatible canonicalization.
   - **Fix (`IMPLEMENTED` / Runtime `UNTESTED`):** Added pure-POSIX `normalize_posix_abs` (no GNU-only `realpath`/`readlink -f`), `assert_no_symlink_chain` (inspects every `/` component + `pwd -P` physical parity), `assert_containment`, and component-by-component `mkdir_safe`.
3. **Mid-Run Failure & Signal Recovery Gap (`install.ps1` & `install.sh`):**
   - **Root Cause:** Rollback instructions were previously printed only after normal loop completion.
   - **Fix (`IMPLEMENTED` / PS `TESTED` / POSIX `UNTESTED`):** Added immediate operation recording plus centralized `try / catch / finally` (`install.ps1`) and `trap EXIT INT TERM` (`install.sh`) emitting exact single-file recovery instructions strictly for current-run created/replaced files, never touching pre-existing, unknown, or protected personal files and never running recursive directory deletes.
4. **Validator Markdown Parser Gaps (`scripts/validate_package.py`):**
   - **Root Cause:** Regex-based scanning previously broke on nested parentheses in destinations, ignored only backtick fences (missing `~~~` tilde fences), did not skip `\` backslash escapes or multi-backtick code spans, and silently skipped HTML links.
   - **Fix (`IMPLEMENTED` & `TESTED`):** Implemented `iter_non_fenced_lines`, `mask_inline_code_and_escapes`, and balanced-parenthesis `scan_line_links`, plus explicit `WARNING` findings on unsupported HTML `<a href>` / `<img src>` tags and non-standard URI schemes.

---

## 2. Files Modified & Added

- **Modified Scripts (`3`):** `scripts/install.ps1`, `scripts/install.sh`, `scripts/validate_package.py`.
- **Modified / Added Tests (`2`):** `scripts/test_validate_package.py` (expanded to `30` focused unit tests), `scripts/test_installer.ps1` (new `14`-test isolated Windows security & failure-injection suite).
- **Reconciled Docs & Manifest (`7`):** `MANIFEST.md` (`58` files total), `README.md`, `docs/INSTALLATION.md`, `KNOWN_LIMITATIONS.md`, `docs/VALIDATION_SUMMARY.md`, `PHASE_3_IMPLEMENTATION_REPORT.md`, `PHASE_3_1_HARDENING_REPORT.md`.

---

## 3. Exact Verification Results

| Check | Classification | Result | Details |
|---|---|---|---|
| **Package Validator (`scripts/validate_package.py`)** | **`TESTED`** | **PASS (`exit=0`)** | Scanned `58` files (`2` plugins, `5` `SKILL.md`s); `errors=0`, `warnings=0`, `info=1`. |
| **Validator Read-Only Parity (`test_01`)** | **`TESTED`** | **PASS** | Pre/post SHA-256 tree snapshot identical (`0` mutations). |
| **Validator Unit Suite (`scripts/test_validate_package.py`)** | **`TESTED`** | **PASS (`30 / 30`, `exit=0`)** | Covers all required Markdown constructs (inline, images, reference links/images, URL-encoded/spaced paths, duplicate anchors, nested parens, backslash escapes, tilde fences, `file://`, root escapes, HTML warnings), `plugin.json`, `5` `SKILL.md`s, `AGENTS.md` size, 8-col history, privacy/secrets, junction/symlink rejection, installer safety, exit code `2`. |
| **PowerShell 5.1 AST Syntax (`install.ps1`, `test_installer.ps1`)** | **`TESTED`** | **PASS (`0` errors)** | Zero syntax errors reported by PowerShell AST parser. |
| **Path Hardening & Reparse Tests (`test_installer.ps1` `Path-01`..`08`)** | **`TESTED`** | **PASS (`8 / 8`)** | Target junction (`Path-01`), parent junction (`Path-02`), intermediate `plugins` junction (`Path-03`), intermediate `skills` junction (`Path-04`), destination path reparse junction fallback (`Path-05`), target with spaces (`Path-06`), nonexistent target under valid parent (`Path-07`), traversal `..` and root drive (`Path-08`). |
| **Failure-Injection & Rollback Tests (`test_installer.ps1` `Fail-01`..`06`)** | **`TESTED`** | **PASS (`6 / 6`)** | Backup creation failure (`Fail-01`), backup hash mismatch (`Fail-02`), copy I/O failure (`Fail-03`), post-copy hash mismatch (`Fail-04`), mid-batch failure after `3` copies with executed rollback preserving pre-existing files (`Fail-05`), simulated Ctrl+C interruption (`Fail-06`). |
| **Bash Syntax Check (`bash -n scripts/install.sh`)** | **`TESTED`** *(Syntax only via Git Bash)* / **`UNTESTED`** *(Runtime)* | **PASS (`exit=0`)** *(Syntax)* | `bash -n` exited `0` and static `V-12` passed; POSIX runtime on Linux/macOS remains **`UNTESTED`**. |
| **Independent Privacy & Manifest Scan** | **`TESTED`** | **PASS (`0` hits)** | Zero personal paths, private repo names, credentials, or unlisted files. |

---

## 4. Remaining Limitations

1. **POSIX Runtime Execution (`scripts/install.sh`):** Authored and statically audited (`V-12`) on Windows; runtime execution and signal traps (`INT`/`TERM`) on Linux and macOS are **`UNTESTED`**.
2. **Windows File Symlink Privilege:** On unprivileged Windows accounts without Developer Mode, `mklink` file symbolic links require elevation; `Path-05` verified destination reparse rejection via junction fallback while `install.ps1` checks `ReparsePoint` identically on both files and directories.
3. **IDE Top-Level Chat & Multi-Workspace Switching:** Remains **`UNTESTED`** as documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).
