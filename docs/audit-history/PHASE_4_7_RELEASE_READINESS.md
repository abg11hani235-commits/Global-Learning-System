> Historical snapshot at commit `3b71a56 (v1.0.0 readiness)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Phase 4.7 — Release Readiness & macOS Verification Plan

- **Date:** 2026-11-26
- **Repository:** Global Learning System (`origin/main` at `3b71a56`; uncommitted working tree ready for release review)
- **Overall Verdict:** **PASS (Phase 4.7 Complete)** — Ready for human release review (Windows & Linux WSL2 Ubuntu verified); **Phase 5 authorization, commit, tag, and push remain WITHHELD**.

---

## 1. Platform Verification Matrix

| Platform / Target | Classification | Evidence |
|---|---|---|
| **Windows (`scripts/install.ps1`)** | **Runtime Verified (`PASS`)** | `16 / 16` isolated tests in [scripts/test_installer.ps1](../../scripts/test_installer.ps1) + `31 / 31` validator unit tests |
| **Linux WSL2 Ubuntu (`scripts/install.sh`)** | **Runtime Verified (`PASS`)** | `27 / 27` isolated tests in [scripts/test_installer.sh](../../scripts/test_installer.sh) on `Ubuntu 26.04.1 LTS` (`GNU bash 5.3.9`) + `bash -n` |
| **macOS (`scripts/install.sh`)** | **Runtime `UNTESTED`** | Zero macOS host/VM/runner available; BSD `cp`/`mkdir`/`stat`/`shasum` and `/private/tmp` physical paths unverified at runtime |
| **macOS Bash 3.2 Compatibility** | **Static Review Only (`UNTESTED` at runtime)** | Static audit verified zero GNU `sort -z`/`realpath` dependencies, guarded empty arrays under `set -u`, and portable `shasum`/`python3` SHA-256 paths |

---

## 2. Package Integrity, Manifest, Privacy & Security Status

### 2.1 Manifest File Classification (`66` Registered Entries)
Every file in the working tree is registered exactly once in [MANIFEST.md](../../MANIFEST.md) (`0` duplicates, `0` missing, `0` unexpected) per project convention:
- **Distributable Runtime Payload (`15` files):** `plugins/` (`8` files), `skills/` (`4` standalone `SKILL.md` files), `scripts/install.ps1`, `scripts/install.sh`, `scripts/validate_package.py`.
- **Documentation, Templates, Prompts, Examples & Experiments (`39` files):** Core guides (`11`: `README.md`, `START_HERE.md`, `LICENSE`, `CONTRIBUTING.md`, `CHANGELOG.md`, `MANIFEST.md`, `KNOWN_LIMITATIONS.md`, `*_CATALOG.md`, `.gitignore`), `docs/` (`5`), `templates/` (`5`), `prompts/` (`11`), `examples/` (`4`), `experiments/` (`3`).
- **Audit Reports & Test Suites (`12` files):** `PHASE_3_IMPLEMENTATION_REPORT.md`, `PHASE_3_1_HARDENING_REPORT.md`, `PHASE_4_6_*` (`2`), `PHASE_4_6_1_*` (`2`), `PHASE_4_7_*` (`3`), `scripts/test_validate_package.py`, `scripts/test_installer.ps1`, `scripts/test_installer.sh`. (`15 + 39 + 12 = 66` total.)

### 2.2 Security, Privacy & Configuration Integrity
- **Security Status:** **PASS** on Windows and Linux WSL2 Ubuntu. All root-to-target reparse/symlink chain checks, containment checks, backup collision guards, SHA-256 verification, partial-copy rollback tracking, protected-file preservation, unknown-file preservation, and `EXIT`/`INT`/`TERM` recovery handlers verified.
- **Privacy & Secret Status:** **PASS** (`0` personal paths, `0` local workspace paths, `0` credentials/tokens, `0` prohibited artifacts via `validate_package.py` `V-09`/`V-10` and independent scan).
- **Host & Git Safety:** `<GEMINI_CONFIG>` unchanged (`12 / 12` baseline SHA-256 hashes verified), sibling workspace untouched, `0` commits/pushes/tags executed.

---

## 3. Known Limitations & Remaining Blockers

1. **macOS Runtime Execution (`UNTESTED`):** Must be executed on an actual macOS machine (covering Apple `/bin/bash` `3.2.57` and BSD utilities) before claiming macOS runtime support.
2. **IDE Top-Level Chat & Multi-Workspace Switching (`UNTESTED`):** As documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md), live IDE chat tabs and automatic multi-window workspace switching were not programmatically tested.
3. **Pre-Flight Bash 3.2 Process-Substitution Tradeoff (`P461-02`, Accepted):** `map_tree` relies on `3< <(...)` (mitigated by pre-flight `validate_package.py`).
4. **Release Authorization Withheld:** Working tree holds local Phase 3.1–4.7 changes ready for human review before any Phase 5 commit/push/tag.

---

## 4. Future macOS Verification Plan (Task H — Not Executed)

Run the following commands on a real macOS host (e.g., Apple Silicon or Intel macOS) from the repository root. Note that `/tmp` on macOS is a symlink to `/private/tmp`, so temporary targets must use physical paths (`/private/tmp/...` or `$(cd "$(mktemp -d)" && pwd -P)`):

```bash
# 1. Record macOS & Bash environment (verify Apple /bin/bash 3.2.x and BSD tools)
sw_vers
/bin/bash --version
command -v bash shasum sha256sum python3 stat mktemp find sort
stat -f '%Su:%Sg %Mp%Lp %N' ./scripts/install.sh

# 2. Static syntax & package validation
/bin/bash -n ./scripts/install.sh
/bin/bash -n ./scripts/test_installer.sh
python3 ./scripts/validate_package.py --root .
python3 ./scripts/test_validate_package.py

# 3. Full isolated 27-test POSIX runtime suite (runs under /private/tmp automatically)
# Covers install, backups, shasum -a 256, spaces/quotes, symlink rejection,
# checksum mismatch, copy failure rollback, SIGINT/SIGTERM traps, and negative guards.
/bin/bash ./scripts/test_installer.sh

# 4. Explicit physical-path dry-run & symlink rejection sanity check
MAC_TMP="$(cd "$(mktemp -d /private/tmp/gls_mac_check.XXXXXX)" && pwd -P)"
/bin/bash ./scripts/install.sh --dry-run --mode plugin --target-dir "$MAC_TMP/target"
# Verify symlinked /tmp is intentionally rejected fail-closed:
/bin/bash ./scripts/install.sh --dry-run --mode plugin --target-dir "/tmp/gls_mac_symlink_reject" || true
rm -rf "$MAC_TMP"
```

*(Note: This plan documents the required macOS verification steps and is NOT a substitute for actual execution on macOS.)*

---

## 5. Final Recommendation

- **Phase 4.7 Verdict:** **PASS** (all actionable Phase 4.6.1 findings `P461-01`, `P461-04`, `P461-05`, `P461-06` resolved and verified; `P461-02`/`P461-03` documented/accepted; Windows & Linux WSL2 Ubuntu suites passing; macOS explicitly marked **`UNTESTED`**).
- **Phase 5 Recommendation:** **Conditional YES for Windows + Linux release review** once the maintainer reviews `git diff` and either (a) runs the Section 4 macOS verification plan on a macOS host or (b) explicitly accepts releasing with macOS documented as **`UNTESTED`**. **Do NOT start Phase 5 without explicit user authorization.**
