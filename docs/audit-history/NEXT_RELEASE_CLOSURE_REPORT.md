> Historical snapshot report for `GLS-NEXT-RELEASE-CLOSURE-007` at branch `phase-1-2-hygiene` (`3b12dc5` + uncommitted local closure diff). Consolidated status lives in [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Next Release Closure Report (`GLS-NEXT-RELEASE-CLOSURE-007`)

- **Date:** 2026-12-13
- **Repository:** `Global-Learning-System` (`branch: phase-1-2-hygiene`)
- **Base `HEAD`:** `3b12dc50f23eb90e0b8a8c3bfcd049f4caedc7eb` (`origin/phase-1-2-hygiene`)
- **Published `origin/main`:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58`
- **Working State:** All local changes preserved uncommitted for maintainer review (`0` commits, pushes, or tags executed).

---

## 1. Executive Summary & Release Decision

**Decision:** **`APPROVED WITH DOCUMENTED LIMITATIONS`**

- All `3` verification suites (`validate_package.py` + `41` validator unit tests, `39` Windows PowerShell 5.1 installer tests, and `43` Linux WSL2 POSIX installer tests) executed cleanly with `0` failures and `0` skipped tests after code/doc edits.
- Package integrity verified `94 / 94` manifest parity (`2` plugins, `5` skills, `12`-file runtime payload [`8` under `plugins/`, `4` under `skills/`], `0` errors, `0` warnings) with Layer 1 always-on size unchanged at `4,334 B` (`< 5,000 B`).
- **Why Conditional / Documented Limitations:** macOS runtime (`scripts/install.sh` under Apple `/bin/bash` `3.2` and BSD `mktemp`) and updated GitHub Actions CI execution (`macos-verify` plus post-`8078a5c` commits and this uncommitted closure diff) remain **`NOT-TESTED`** locally until pushed and verified in Phase 4.

---

## 2. Scope & Findings

| Finding / Area | Severity | Evidence Label | Resolution & Exact Reference |
|---|---|---|---|
| **Bash Exclusive `mktemp` Staging & Array Guard** | `MEDIUM` | **`IMPLEMENTED`**, **`RUNTIME-TESTED`** *(WSL2 Linux)* / **`NOT-TESTED`** *(macOS BSD)* | Verified [scripts/install.sh](../../scripts/install.sh) (`L377`, `L504`) uses exclusive `mktemp "${dest}.tmp.$$.XXXXXX"` and `mktemp "${backup_path}.tmp.$$.XXXXXX"` (trailing `X`s, zero GNU-only flags); added Bash 3.2 `set -u` empty-array guard on `parts[@]` in `normalize_posix_abs` (`L154–162`). Verified GNU `mktemp` same-dir behavior in WSL2 `/tmp`. |
| **`V-12` Validator Parity for `mktemp`** | `MEDIUM` | **`IMPLEMENTED`**, **`RUNTIME-TESTED`** | Added `"mktemp"` required token and `exclusive mktemp staging call` structural regex to [scripts/validate_package.py](../../scripts/validate_package.py) (`L877–892`), updated negative comment tests (`test_36`, `test_39`), and added `test_41_missing_mktemp_staging_in_posix_installer_rejected` in [scripts/test_validate_package.py](../../scripts/test_validate_package.py) (`41 / 41 PASS`). |
| **CI Workflow `macos-verify` & Local YAML Parse** | `LOW` | **`IMPLEMENTED`**, **`STATICALLY-REVIEWED`**, **`NOT-TESTED`** *(remote CI)* | Audited [.github/workflows/ci.yml](../../.github/workflows/ci.yml) (`permissions: contents: read`, full commit SHA pins `11d5960a...` / `a26af69b...`, `timeout-minutes: 15`, zero `\|\| true`, fail-closed `/bin/bash 3.2` assertion + `PATH="/bin:/usr/bin:$PATH"`); added `uname -a` (`L67`). Parsed cleanly via WSL `PyYAML 6.0.3`. |
| **Release-Epoch Grouping & Documentation Reconciliation** | `LOW` | **`IMPLEMENTED`**, **`RUNTIME-TESTED`** *(V-14 & V-06)* | Grouped [docs/audit-history/README.md](./README.md) per release (`v1.0.0`, `v1.0.1`, `v1.0.2`, `Post-v1.0.2`), added immutable snapshot pointers, updated [VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md), [README.md](../../README.md), [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md), [CHANGELOG.md](../../CHANGELOG.md), and [MANIFEST.md](../../MANIFEST.md) (`94` files). |
| **User-Space Shell/PowerShell TOCTOU Window** | `LOW` | **`ACCEPTED-RISK`** | Staging narrows check-to-write races, but portable shell/PS primitives lack kernel `O_NOFOLLOW`/`openat2` directory descriptors; documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). |

---

## 3. Executed Verification Commands & Observed Results (Post-Edit)

> [!NOTE]
> Code, script, workflow, and core doc suites below executed after all code and primary documentation edits (`task-1220` / GNU `mktemp` probe). Only this report file was finalized afterward, followed by a post-report re-run of `validate_package.py`, `test_validate_package.py`, and `git diff --check`.

- **Windows Host:** `Microsoft Windows 11 Pro (10.0.26300)`, `PowerShell 5.1.26100.10248`, `Python 3.12.10`
- **WSL2 Host:** `Ubuntu 26.04.1 LTS`, `Linux 6.18.58.1-microsoft-standard-WSL2 x86_64`, `GNU bash 5.3.9(1)-release`, `Python 3.14.4`, `PyYAML 6.0.3`

| Suite / Check | Exact Command | Environment | Exit Code | Observed Result | Classification |
|---|---|---|---|---|---|
| **PowerShell AST Parse** | `Parser::ParseFile` on [install.ps1](../../scripts/install.ps1) & [test_installer.ps1](../../scripts/test_installer.ps1) | Windows PS 5.1 | `0` | `AST install.ps1 errors=0`, `AST test_installer.ps1 errors=0` | `RUNTIME-TESTED` |
| **Package Validator (Win)** | `& '<python312>' -B scripts/validate_package.py --root .` | Win / Python 3.12.10 | `0` | `Scanned 94 files (2 plugins, 5 skills); errors=0, warnings=0` | `RUNTIME-TESTED` |
| **Validator Unit Tests (Win)** | `& '<python312>' -B scripts/test_validate_package.py` | Win / Python 3.12.10 | `0` | `Ran 41 tests in 22.750s -> OK` (`41` pass, `0` fail, `0` skip) | `RUNTIME-TESTED` |
| **Windows Installer Suite** | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test_installer.ps1` | Windows PS 5.1 | `0` | `INSTALLER_TEST_SUMMARY: passed=39 failed=0 skipped=0` | `RUNTIME-TESTED` |
| **Bash Syntax Checks** | `wsl -d Ubuntu -- bash -n scripts/install.sh` & `scripts/test_installer.sh` | WSL2 Bash 5.3.9 | `0` | `exit=0`; `CRLF_SH=[]` (LF verified) | `RUNTIME-TESTED` |
| **POSIX Installer Suite (WSL2)** | `wsl -d Ubuntu -- bash scripts/test_installer.sh` | WSL2 Bash 5.3.9 | `0` | `RUNNING_WITH=/usr/bin/bash 5.3.9(1)-release`; `passed=43 failed=0` | `RUNTIME-TESTED` |
| **Package Validator (WSL2)** | `wsl -d Ubuntu -- python3 -B scripts/validate_package.py --root .` | WSL2 Python 3.14.4 | `0` | `Scanned 94 files (2 plugins, 5 skills); errors=0, warnings=0` | `RUNTIME-TESTED` |
| **Validator Unit Tests (WSL2)** | `wsl -d Ubuntu -- python3 -B scripts/test_validate_package.py` | WSL2 Python 3.14.4 | `0` | `Ran 41 tests in 28.188s -> OK` (`41` pass, `0` fail, `0` skip) | `RUNTIME-TESTED` |
| **GNU `mktemp` Probe (WSL2)** | `mktemp "$d/probe.tmp.$$.XXXXXX"` (via stdin heredoc) | WSL2 GNU `mktemp` | `0` | `GNU_MKTEMP_PROBE_OK path=/tmp/gls_mktemp_probe_W4bHUN/probe.tmp.330.HD7TRQ size=0` | `RUNTIME-TESTED` |
| **CI YAML Parse** | WSL `PyYAML 6.0.3` `yaml.safe_load` on [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | WSL2 Python 3.14.4 | `0` | `YAML_VALID_OK jobs=linux-verify,macos-verify,windows-verify` | `STATICALLY-REVIEWED` |
| **Git Hygiene** | `git diff --check` | Windows Git | `0` | Clean whitespace check (`exit=0`) | `RUNTIME-TESTED` |

---

## 4. Platform Coverage, Manifest Integrity & Remaining Risks

### Platform & CI Coverage

| Target / Environment | Status | Evidence Label | Notes |
|---|---|---|---|
| **Windows 11 / PS 5.1 / Python 3.12** | Pass (`39/39` installer, `41/41` validator) | `RUNTIME-TESTED` | Local execution on `phase-1-2-hygiene` uncommitted closure state |
| **WSL2 Ubuntu 26.04 / GNU Bash 5.3.9** | Pass (`43/43` installer, `41/41` validator) | `RUNTIME-TESTED` | GNU `mktemp` and POSIX installer exercised in isolated temp dirs |
| **macOS / Apple `/bin/bash 3.2` / BSD `mktemp`** | Untested locally | `NOT-TESTED` | Compatible syntax/flags verified statically; real execution awaits Phase 4 CI |
| **GitHub Actions (`.github/workflows/ci.yml`)** | Updated locally, not triggered on remote | `NOT-TESTED` | Updated `macos-verify` (`uname -a`) and closure diff uncommitted |

### Manifest & Integrity Snapshot

- **Manifest Parity:** `MANIFEST=94`, `UNIQUE=94`, `DISK=94`, `DIFF=set()` (`2` plugins, `5` skills, `12`-file runtime payload [`8` under `plugins/`, `4` under `skills/`]).
- **Layer 1 Size Cap:** `4,334 B` combined (`1,692 B` + `2,642 B` `< 5,000 B` hard limit).
- **Protected Environment:** `<GEMINI_CONFIG>` `11 / 11` SHA-256 baseline match (`CFG_ALL_MATCH=True`); sibling workspace untouched.

### Remaining Accepted Risks

- **User-Space TOCTOU Race Window (`LOW`, `ACCEPTED-RISK`):** Exclusive `mktemp` staging removes avoidable staging-path races on collision, but portable shell and PowerShell APIs lack kernel `openat2`/`O_NOFOLLOW` directory-descriptor guarantees between path validation and filesystem write/rename operations (see [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md)).

---

## 5. Maintainer Next Steps (Phase 4 Stop Gate)

`MAINTAINER NEXT STEPS: review git diff, commit, push the branch, open GitHub Actions, confirm linux-verify, windows-verify, macos-verify for the exact commit, and send me the macos-verify log.`

---

## 6. Addendum — EOL Hardening (`GLS-EOL-HARDENING-008`, 2026-12-13)

- **Scope:** Prevent Windows `core.autocrlf=true` line-ending corruption (`$'\r': command not found` and `LF will be replaced by CRLF` warnings) on POSIX shell scripts while preserving the staged `GLS-NEXT-RELEASE-CLOSURE-007` index untouched for separate maintainer commits.
- **Step 1 Baseline (`phase-1-2-hygiene`, `HEAD=3b12dc5`):** `core.autocrlf=true`; zero `.gitattributes`; `94 / 94` tracked files indexed as `i/lf` (zero `i/crlf` or `i/mixed`, both `*.sh` files `i/lf w/lf`); unmanifested root `.gitattributes` confirmed to emit `WARNING (V-02)` (`errors=0, warnings=1`).

### Files Created / Modified (`GLS-EOL-HARDENING-008`)

- Created [.gitattributes](../../.gitattributes) (`*.sh text eol=lf` only; zero side-effect diffs on existing `94` tracked files; `scripts/install.sh` and `scripts/test_installer.sh` report `i/lf w/lf attr/text eol=lf`).
- Modified [validate_package.py](../../scripts/validate_package.py) (`V-15`: fails closed with `ERROR` if any `*.sh` working-tree file contains CR `0x0D` bytes).
- Modified [test_validate_package.py](../../scripts/test_validate_package.py) (added `test_42_shell_script_cr_bytes_rejected`; `42` total unit tests).
- Modified [MANIFEST.md](../../MANIFEST.md) (`95` entries; runtime payload unchanged at `12`, Layer 1 unchanged at `4,334 B`), [README.md](../../README.md), [VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md), [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md), and [CHANGELOG.md](../../CHANGELOG.md).

### Verification Summary (`GLS-EOL-HARDENING-008`, Observed Runtime Results)

| Check | Command | Environment | Exit Code | Observed Result | Classification |
|---|---|---|---:|---|---|
| **PowerShell AST** | `Parser::ParseFile` (`install.ps1`, `test_installer.ps1`) | Win 11 / PS 5.1 | `0` | `AST install.ps1 errors=0`, `AST test_installer.ps1 errors=0` | `RUNTIME-TESTED` |
| **Package Validator (Win)** | `& '<python312>' -B scripts/validate_package.py --root .` | Win / Py 3.12.10 | `0` | `Scanned 95 files (2 plugins, 5 skills); errors=0, warnings=0` | `RUNTIME-TESTED` |
| **Validator Unit Suite (Win)** | `& '<python312>' -B scripts/test_validate_package.py` | Win / Py 3.12.10 | `0` | `Ran 42 tests -> OK` (`42` pass, `0` fail, `0` skip) | `RUNTIME-TESTED` |
| **Windows Installer Suite** | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/test_installer.ps1` | Win 11 / PS 5.1 | `0` | `passed=39 failed=0 skipped=0` | `RUNTIME-TESTED` |
| **Bash Syntax & Suite (WSL2)** | `wsl -d Ubuntu -- bash -n` + `bash scripts/test_installer.sh` | WSL2 Bash 5.3.9 | `0` | `bash -n` `exit=0`; `passed=43 failed=0` | `RUNTIME-TESTED` |
| **Validator & Unit Suite (WSL2)** | `wsl -d Ubuntu -- python3 -B scripts/validate_package.py --root .` & `test_validate_package.py` | WSL2 Py 3.14.4 | `0` | `95` files `errors=0, warnings=0`; `42 / 42 OK` | `RUNTIME-TESTED` |
| **Git & EOL Integrity** | `git diff --check`, `git diff --cached --check`, `git ls-files --eol` | Win Git | `0` | Both `diff --check` `exit=0`; `*.sh` `i/lf w/lf attr/text eol=lf` (`0` CR bytes) | `RUNTIME-TESTED` |
| **Protected Config Hashes** | SHA-256 baseline check on `<GEMINI_CONFIG>` | Win / Py 3.12.10 | `0` | `12 / 12` SHA-256 baseline match (`CFG_ALL_MATCH=True`) | `RUNTIME-TESTED` |

### Remaining Limitations & Untested Scope

- **macOS & GitHub Actions:** macOS (`/bin/bash 3.2`, BSD `mktemp`) and updated GitHub Actions CI runs remain **`NOT-TESTED`** until pushed and executed on GitHub runners.
- **Non-Shell EOL Defaults:** Non-shell tracked files (`*.py`, `*.md`, `*.yml`, `*.ps1`) keep repository defaults (`i/lf` index with Windows `core.autocrlf=true` checkout behavior) (`STATICALLY-REVIEWED`).
- **Residual User-Space TOCTOU Window:** Remains **`ACCEPTED-RISK`** (`LOW`).

`MAINTAINER NEXT STEPS: review git diff, commit, push, confirm CI for this commit.`
