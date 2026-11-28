> Historical snapshot at commit `pre-3b71a56 (v1.0.0 POSIX verification)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.6 — POSIX Installer Verification & Cross-Platform Security Report

- **Date:** 2026-11-26
- **Scope:** Verification and remediation of [scripts/install.sh](../../scripts/install.sh) in isolated temporary directories without touching `<GEMINI_CONFIG>`, the sibling workspace, or Git history/remotes.
- **Release Gate Status:** **PASS (Linux & Static Analysis)** / **UNTESTED (macOS)** — *Phase 5 authorization and publishing remain withheld pending explicit release approval.*
- **Phase 4.7 Clarification (2026-11-26):** Historical Phase 4.6 results (`20 / 20` on WSL2 Ubuntu) below are preserved as observed at Phase 4.6. Subsequent Phase 4.7 remediation expanded [scripts/test_installer.sh](../../scripts/test_installer.sh) to `27 / 27` passing tests (`P461-01`, `P461-05`) and synchronized documentation (`P461-06`). Windows and Linux WSL2 Ubuntu are runtime verified; macOS runtime remains **`UNTESTED`** (macOS Bash `3.2` compatibility is static review only).

---

## Executive Platform Summary

| Axis | Verdict | Scope & Evidence |
|---|---|---|
| **LINUX** | **PASS** | Executed in real Linux kernel (`WSL2 Ubuntu 26.04.1 LTS`, `Linux 6.18.58.1-microsoft-standard-WSL2 x86_64`, `GNU bash 5.3.9(1)-release`) inside isolated `/tmp/gls_posix_suite_*` disposable directories. Baseline run: `11 / 16` passed (`5` defects confirmed). Post-remediation run via [scripts/test_installer.sh](../../scripts/test_installer.sh): `20 / 20` passed (`exit=0`). |
| **MACOS** | **UNTESTED** | No macOS host, VM, or runner is available in this environment. Runtime behavior, BSD utilities, macOS Bash `3.2.57`, and macOS `/tmp` -> `/private/tmp` symlink interactions were **NOT** executed on macOS and are explicitly marked **UNTESTED**. |
| **WINDOWS REGRESSION** | **PASS** | [scripts/test_installer.ps1](../../scripts/test_installer.ps1) (`16 / 16`, `exit=0`), [scripts/test_validate_package.py](../../scripts/test_validate_package.py) (`31 / 31`, `exit=0`), and [scripts/validate_package.py](../../scripts/validate_package.py) (`errors=0, warnings=0`, `exit=0`). |
| **STATIC ANALYSIS** | **PASS** | `bash -n scripts/install.sh` (`exit=0`), `bash -n scripts/test_installer.sh` (`exit=0`), manual POSIX/Bash-3.2/BSD audit, and validator `V-12` static safety checks (`exit=0`). (`shellcheck` is not installed in the Ubuntu image.) |

---

## 1. Environment Assessment

- **Host OS:** Microsoft Windows 11 Pro (`10.0.26300 N/A Build 26300`)
- **Linux Runtime Environment:** WSL2 `Ubuntu 26.04.1 LTS` (`Linux 6.18.58.1-microsoft-standard-WSL2 #1 SMP PREEMPT_DYNAMIC x86_64 GNU/Linux`)
- **Shell & Runtime Utilities Observed in WSL2 Ubuntu:**
  - `bash`: `/usr/bin/bash` — `GNU bash, version 5.3.9(1)-release (x86_64-pc-linux-gnu)`
  - `python3`: `/usr/bin/python3` — `Python 3.14.4` (`python` bare binary absent)
  - `sha256sum`: `/usr/bin/sha256sum`
  - `shasum`: `/usr/bin/shasum`
  - `awk`, `find`, `sort`, `mktemp`, `stat`, `realpath`, `readlink`, `git`: present under `/usr/bin/`
  - `shellcheck`: **MISSING**
- **macOS Environment:** Unavailable (`0` macOS hosts/VMs). All macOS runtime behavior remains **UNTESTED**.

---

## 2. Static Shell Verification (`scripts/install.sh`)

- Syntax checks (`bash -n`) passed (`exit=0`) on both the baseline and remediated [scripts/install.sh](../../scripts/install.sh) as well as [scripts/test_installer.sh](../../scripts/test_installer.sh), and LF (`\n`) line endings were verified.
- Audited quoting, `set -euo pipefail`, `normalize_posix_abs`, `assert_no_symlink_chain`, `assert_containment`, `mkdir_safe`, `sha256_file`, `process_file`, `map_tree`, `print_transaction_report`, and `EXIT`/`INT`/`TERM` traps.
- Identified **7 confirmed defects/hardening gaps** (`POSIX-01` through `POSIX-07`) and **1 macOS informational caveat** (`POSIX-08`), including three high-severity issues that directly failed Linux runtime tests or would break macOS BSD utilities (`mkdir_safe` missing parent creation, `map_tree` stdin FD collision with interactive `read`, GNU-only `sort -z`, and replacement `cp` rollback tracking).

---

## 3. Security & Cross-Platform Findings

### `POSIX-01` — HIGH — Missing Parent Directory Creation Failure in `mkdir_safe`
- **Evidence:** Baseline `scripts/install.sh` (`mkdir_safe`) called `mkdir "$curr"` only on `$target_root` and subdirectories beneath `$target_root`, without creating missing intermediate parents of `$target_root` (e.g., `$HOME/.gemini` before `$HOME/.gemini/config`).
- **Impact:** Installation failed with `mkdir: No such file or directory` on any fresh system or nested target path whose parent directories did not already exist, including paths with spaces (`T08`) and single quotes (`T09`).
- **Reproduction:** Baseline `scripts/install.sh --mode skills-only --target-dir "$TMP_ROOT/dir with spaces/.gemini/config"` exited `1` with `mkdir: No such file or directory`.
- **Remediation (Fixed):** Replaced `$rel`-only creation in [scripts/install.sh](../../scripts/install.sh#L205-L239) with component-by-component directory traversal from `/` down to `$dir_path`, creating each missing directory with `mkdir "$curr"` (never `mkdir -p`) and re-running `assert_no_symlink_chain "$dir_path" 1`.
- **Regression Test:** `T08` and `T09` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-02` — HIGH — `map_tree` Stdin Redirection Hijacks Interactive `read` Prompt
- **Evidence:** Baseline `map_tree` fed `while IFS= read -r -d '' f` via FD `0` (`< <(...)`), causing `read -r -p "Modified file exists..." reply` inside `process_file` to read from the `find` stream instead of user stdin, hitting EOF (`exit=1` under `set -e`) or truncating remaining files.
- **Impact:** Interactive confirmation without `--yes` failed immediately (`T15` baseline) instead of reading `[y/N]` user responses.
- **Reproduction:** Baseline `printf 'y\ny\n' | scripts/install.sh --mode skills-only --target-dir "$T15"` exited `1` with modified files untouched.
- **Remediation (Fixed):** Switched `map_tree` ([scripts/install.sh](../../scripts/install.sh#L464-L486)) to read on dedicated file descriptor `3` (`read -r -d '' -u 3 f ... 3< <(...)`) and guarded `read -r -p ... reply || reply=""` ([scripts/install.sh](../../scripts/install.sh#L401-L403)) so EOF defaults safely to `[N]`.
- **Regression Test:** `T17` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-03` — HIGH — GNU-Only `sort -z` Fails Silently on macOS BSD `sort`
- **Evidence:** Baseline `map_tree` used `find "$src_base" -type f -print0 | sort -z`. macOS BSD `sort` rejects `-z` (`illegal option -- z`), and failures inside process substitution `< <(...)` are ignored by `set -euo pipefail`.
- **Impact:** On macOS, `map_tree` would emit an error and install zero files while exiting `0`.
- **Reproduction:** Static inspection against BSD `sort` flags (macOS runtime itself remains `UNTESTED`).
- **Remediation (Fixed):** Replaced `find ... -print0 | sort -z` in [scripts/install.sh](../../scripts/install.sh#L464-L486) with portable `$PYTHON_BIN` `os.walk(..., followlinks=False)` sorting and `\0`-delimited emission.
- **Regression Test:** Exercised across `T01`–`T20` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-04` — HIGH — Replacement Copy Failure Omits Rollback Command & Backup Path Lacks Symlink/Collision Guard
- **Evidence:** Baseline `cp "$src" "$dest"` ran under `set -e` before `BACKUP_DESTS` / `BACKUP_SRCS` were appended, so a failed replacement write (e.g., mid-write I/O error truncating `$dest`) exited without recording the restore `cp` command (`T13` baseline left `CORRUPTED_PARTIAL` with empty rollback output). Additionally, `cp "$dest" "$backup_path"` did not check whether `$backup_path` already existed or was a symlink.
- **Impact:** Failed replacement writes lacked rollback restore commands in the Failure Recovery Report, and a pre-planted symlink at `.bak.<TIMESTAMP>` could be followed by `cp`.
- **Reproduction:** Baseline `T13` (`cp` shim writing `CORRUPTED_PARTIAL` and exiting `1`) produced `rb13=""` in the Failure Recovery Report.
- **Remediation (Fixed):** Added pre-copy `[[ -e "$backup_path" || -L "$backup_path" ]]` fail-closed guard, explicit `if ! cp ...` error handling on backup creation, new-file creation (recording partial new file if created), and replacement writes (recording `BACKUP_DESTS`/`BACKUP_SRCS` before exiting) in [scripts/install.sh](../../scripts/install.sh#L341-L462).
- **Regression Test:** `T12`, `T13`, `T14`, `T15`, `T16` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-05` — MEDIUM — Bash 3.2 `set -u` Empty Array Unbound Variable Risk in `mkdir_safe`
- **Evidence:** Baseline `mkdir_safe` sliced `$rel` and expanded `"${segs[@]}"` unconditionally; when `dir_path == target_root`, `$rel` is empty and Bash `< 4.4` (including macOS `/bin/bash` `3.2.57`) raises `unbound variable` under `set -u`.
- **Impact:** Would abort `mkdir_safe` on macOS `/bin/bash` whenever `dir_path == target_root`.
- **Reproduction:** Static inspection against Bash `3.2` `nounset` semantics.
- **Remediation (Fixed):** Unified `mkdir_safe` ([scripts/install.sh](../../scripts/install.sh#L211-L237)) to iterate over `"${segs[@]}"` only when `${#segs[@]} -gt 0` (and `${dir_path#/}` is always non-empty after `normalize_posix_abs`).
- **Regression Test:** Verified via `T01`–`T20` on Linux (`BASH_VERSION` 5.3); Bash 3.2 runtime on macOS remains `UNTESTED`.

### `POSIX-06` — MEDIUM — Special Files (FIFOs/Sockets/Devices), Intermediate Non-Directories, and Control Characters
- **Evidence:** Baseline `process_file` checked `-L` and `-d` before calling `sha256_file "$dest"`, allowing a FIFO (`mkfifo`) at `$dest` to hang `sha256sum` indefinitely; `assert_no_symlink_chain` did not fail explicitly on intermediate regular-file path components; `normalize_posix_abs` stopped at `\n` inside `read -ra`.
- **Impact:** Pre-planted FIFO could hang the installer; multiline paths bypassed full normalization.
- **Reproduction:** Static inspection + `T11` / `T18`.
- **Remediation (Fixed):** Added `[[ ! -f "$dest" ]]` rejection in `process_file` ([scripts/install.sh](../../scripts/install.sh#L373-L377)), intermediate non-directory check in `assert_no_symlink_chain` ([scripts/install.sh](../../scripts/install.sh#L160-L164)), and newline/CR rejection in `normalize_posix_abs` ([scripts/install.sh](../../scripts/install.sh#L110-L113)).
- **Regression Test:** `T11` and `T18` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-07` — LOW — `sha256_file` Escaped Prefix, Pre-Flight `FAIL_REASON`, and `SIGTERM` Exit Code
- **Evidence:** GNU `sha256sum`/`shasum` prefix digests with `\` when filenames contain backslashes/newlines; pre-flight `validate_package.py` failure left `FAIL_REASON` empty; `on_signal TERM` exited `130` instead of `143`.
- **Impact:** Minor diagnostic and signal-exit-code fidelity gaps.
- **Remediation (Fixed):** Verified Python `>= 3.8` interpreter discovery, explicit pre-flight `FAIL_REASON`, 64-hex validation + backslash stripping in `sha256_file`, and `130`/`143` exit mapping in `on_signal` ([scripts/install.sh](../../scripts/install.sh#L94-L101), [L269-L308](../../scripts/install.sh#L269-L308)).
- **Regression Test:** `T19` and `T20` in [scripts/test_installer.sh](../../scripts/test_installer.sh).

### `POSIX-08` — INFO — macOS Symlinked System Roots (`/tmp` -> `/private/tmp`, `/var` -> `/private/var`)
- **Evidence:** `assert_no_symlink_chain` rejects any path traversing a symlink, including `/tmp` and `/var` on macOS (while `$HOME/.gemini/config` under `/Users/<user>` does not traverse `/tmp` or `/var`).
- **Impact:** Intentional fail-closed behavior; macOS callers/tests targeting temp dirs must resolve physical paths (e.g., `/private/tmp/...`), as implemented in [scripts/test_installer.sh](../../scripts/test_installer.sh#L13-L16).

---

## 4. Modifications Made

1. [scripts/install.sh](../../scripts/install.sh) — Remediated `POSIX-01` through `POSIX-07` with minimal targeted changes; preserved LF (`\n`) line endings and all existing CLI flags and protected-file rules.
2. [scripts/test_installer.sh](../../scripts/test_installer.sh) — Added a 20-test isolated POSIX test & regression suite covering all required scenarios (`T01`–`T20`), using disposable `mktemp -d` directories.
3. [MANIFEST.md](../../MANIFEST.md) — Registered `PHASE_4_6_POSIX_VERIFICATION_REPORT.md`, `PHASE_4_6_TEST_RESULTS.md`, and `scripts/test_installer.sh` (updating Scripts count from `5` to `6`).
4. [PHASE_4_6_POSIX_VERIFICATION_REPORT.md](./PHASE_4_6_POSIX_VERIFICATION_REPORT.md) & [PHASE_4_6_TEST_RESULTS.md](./PHASE_4_6_TEST_RESULTS.md) — Phase 4.6 deliverables.

All pre-existing uncommitted repository changes were preserved untouched; no Git commits, pushes, resets, checkouts, or cleans were executed.

---

## 5. Remaining Limitations

1. **macOS Runtime Execution (`UNTESTED`):** No macOS environment is available here. Executing `scripts/test_installer.sh` on an actual macOS host (covering Bash `3.2.57`, BSD `cp`/`mkdir`/`shasum`, and `/private/tmp` physical paths) remains required before claiming macOS runtime verification.
2. **Linux Environment Caveat:** Linux verification ran inside WSL2 (`Ubuntu 26.04.1 LTS`, kernel `6.18.58.1-microsoft-standard-WSL2`) using native Linux `/tmp` directories for all target operations; native bare-metal Linux was not separately tested, though WSL2 provides a real Linux kernel and GNU userland.
3. **`shellcheck` Absent:** `shellcheck` is not installed in the WSL2 Ubuntu image; static analysis relied on `bash -n`, validator `V-12`, and manual inspection.
4. **Release Authorization Withheld:** Per Phase 4.6 scope, Phase 5 is not authorized and nothing has been committed or published.
