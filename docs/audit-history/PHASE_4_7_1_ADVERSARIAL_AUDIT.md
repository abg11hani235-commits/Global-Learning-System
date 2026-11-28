> Historical snapshot at commit `3b71a56 (v1.0.0 adversarial audit)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.7.1 — Final Adversarial Release Audit

- **Date:** 2026-11-27
- **Scope:** Independent adversarial review of Phase 4.7 implementation ([scripts/install.sh](../../scripts/install.sh), [scripts/test_installer.sh](../../scripts/test_installer.sh), [MANIFEST.md](../../MANIFEST.md), and Phase 4.7 deliverables) without modifying `<GEMINI_CONFIG>`, the sibling folder, or Git history/remotes.
- **Overall Verdict:** **`PASS`** (after minimal scoped remediation of `P461-02` and adversarial test tightening; **Windows `PASS`**, **Linux WSL2 Ubuntu `PASS` (`30 / 30`)**, **macOS runtime `UNTESTED`**, Phase 5 **NOT** authorized).

---

## 1. Task 1 — Adversarial Investigation & Remediation of `P461-02`

### 1.1 Empirical Baseline Reproduction (Before Phase 4.7.1 Fix)
Adversarial testing of `map_tree` in Phase 4.7's `scripts/install.sh` (`3< <(python3 -c 'os.walk(...)')`) inside disposable `/tmp/gls_p46102_adv_*` directories proved that `P461-02` was **not** a benign `LOW / ACCEPTED` limitation — it caused **silent incomplete/empty installations exiting `0`**:

| Adversarial Scenario | Pre-Fix Behavior Observed | Verdict |
|---|---|---|
| **A. Python producer crash (`exit 1`)** | `RC=0`, `files_created=0` (`install.sh` exited `0` having installed zero files) | **FAIL CLOSED VIOLATED** |
| **B. Incomplete stream + `exit 1`** | `while read` exited `0` at EOF; failed only if a later loop failed | **FAIL CLOSED VIOLATED** |
| **C. Unreadable subdir (`chmod 000`, UID `1000`) after preflight** | `RC=0`, `files_created=7` (`os.walk` ignored `PermissionError` by default and silently skipped `SKILL.md`) | **FAIL CLOSED VIOLATED** |
| **D. File removed between preflight and `map_tree`** | `RC=0`, `files_created=7` (silently omitted deleted file) | **FAIL CLOSED VIOLATED** |
| **E. Malformed no-NUL producer output** | `RC=0`, `files_created=0` (`read -r -d ''` silently dropped unterminated record) | **FAIL CLOSED VIOLATED** |

### 1.2 Minimal Scoped Remediation (`P461-02` -> **FIXED**)
Preserved the Bash 3.2-compatible `3< <(...)` stream architecture without introducing temp files or Bash 4+ `wait $!`, and added a fail-closed sentinel + manifest-parity check in `map_tree` ([scripts/install.sh](../../scripts/install.sh#L464-L546)):
1. **Producer checks (`Python`):**
   - Verifies `os.path.isdir(base)` exists.
   - Attaches `onerror=_on_walk_error` to `os.walk(base, followlinks=False, ...)` so any `PermissionError`/`OSError` raises immediately.
   - Rejects symlinks (`os.path.islink`) and non-regular files in the source tree.
   - Compares enumerated relative paths 1:1 against expected `MANIFEST.md` entries under `$src_base` (closing the TOCTOU window between preflight `validate_package.py` and `map_tree`).
   - Emits `P:<path>\0` for each file, flushes, and emits `DONE\0` only on full success (or `ERR:<msg>\0` + `exit 1` on error).
2. **Consumer checks (`Bash`):**
   - Rejects any `ERR:*`, malformed record, or path outside `"$src_base/"*`.
   - Requires `done_seen=1` after the `while` loop; any producer crash, truncation, or missing `DONE` sentinel exits `1` and triggers `FAILURE RECOVERY REPORT` + rollback for any files already created in that run.
3. **Regression Coverage (`T28`, `T29`, `T30`):** Added to [scripts/test_installer.sh](../../scripts/test_installer.sh) — covering producer crash (`T28A`), malformed no-NUL output (`T28B`), partial stream `P:` truncation + `rm -f` rollback preserving pre-existing files (`T28C`), TOCTOU source file removal (`T29`), and `chmod 000` unreadable source subdirectory (`T30`).

---

## 2. Task 2 — Verification of `P461-03` & Remaining Dispositions

- **`P461-03` (`cp "$dest" "$backup_path"` without `-p`) — Verdict: `ACCEPTED` (Verified):**
  - All backed-up targets are `.md` and `.json` configuration/documentation files (no executables or setuid binaries).
  - Restoration via `cp '<backup>' '<dest>'` writes exact SHA-256-verified bytes back into `$dest` (preserving `$dest`'s inode/mode if present, or umask `0644` if recreated).
  - Omitting `-p` avoids cross-mount `xattr`/`ACL`/`chown` failures (consistent with `install.ps1` `Copy-Item`), and `<GEMINI_CONFIG>` lives under the invoking user's `$HOME`.
- **Disposition Summary Across Prior Findings:**
  - `P461-01`: **FIXED** (verified)
  - `P461-02`: **FIXED** *(promoted from `ACCEPTED` in Phase 4.7.1 after empirical failure reproduction)*
  - `P461-03`: **ACCEPTED** (verified)
  - `P461-04`: **FIXED** (verified)
  - `P461-05`: **FIXED** (verified)
  - `P461-06`: **FIXED** (verified)

---

## 3. Task 3 — Adversarial Review of `T11` and `T21`–`T30`

- **`T11` (Traversal / Root / `\n`):** Asserts both exact exit codes (`2`/`!=0`) and exact error substrings + `FAILURE RECOVERY REPORT`. Low false-positive risk.
- **`T21` & `T22` (New-file hash mismatch & partial `cp` failure):** Verified `eval` rollback removes only the 1 partial file while keeping pre-existing `KEEP_T21` intact.
- **`T23` (`HOME=""`):** Tightened to also assert `"$OUT23" != *"[PRE-FLIGHT]"*`, proving abort occurred at `HOME` resolution rather than downstream.
- **`T24` (`-d "$dest"`) & `T25` (`BACKUP_CREATE`):** Verified exact branch messages (`"directory exists where file expected"`, `"FAILED BACKUP_CREATE"`) and intact sentinel/user files.
- **`T26` (Malformed digest & command failure):** Tightened `T26B` to assert `"$OUT26B" == *"Simulated checksum binary failure"*` so it cannot pass due to an unrelated early failure.
- **Bash 3.2 Portability Fix in Test Shims:** Replaced bash-4.2+ negative slice `${@: -1}` in `test_installer.sh` shims (`T14`, `T15`, `T21`, `T26A`, `T27`) with universal `${!#}` (`cleanup` also runs `chmod -R u+rwx "$TMP_ROOT"` before `rm -rf`).

---

## 4. Release Integrity, macOS Status & Remaining Risks

- **Manifest (`68` files):** `MANIFEST.md` matches disk `1:1` (`0` duplicates, `0` missing, `0` unexpected); `validate_package.py` passes (`errors=0, warnings=0`).
- **Privacy & Host Safety:** `0` personal paths, local workspace paths, or secrets; `<GEMINI_CONFIG>` untouched; the sibling workspace folder untouched; zero commits/pushes/tags.
- **macOS Status:** Explicitly **`UNTESTED`** at runtime (static Bash `3.2` review only; no macOS environment available).
- **Remaining Risks:**
  1. Actual macOS runtime execution (Bash `3.2.57`, BSD `cp`/`shasum`, `/private/tmp`) remains unexecuted until run on macOS.
  2. Live IDE top-level chat and multi-workspace switching remain **`UNTESTED`** per [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).
  3. Phase 5 authorization remains **WITHHELD**.
