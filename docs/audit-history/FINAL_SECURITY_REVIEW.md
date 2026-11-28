> Historical snapshot at commit `0a18e49 / 8078a5c (v1.0.1–v1.0.2)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Final Security Review — Global Learning System (`GLS-FINAL-ENGINEERING-COMPLETION-005`)

- **Date:** 2026-11-27
- **Base Commit:** `0a18e49c1cbdedeadac409ab2155bcbd81f03d8a` (`origin/main`)
- **Evidence Labels Used:** `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED`, `STATICALLY-REVIEWED`, `NOT-TESTED`, `ACCEPTED-RISK`

---

## 1. Security Control Posture Across Complete Lifecycle

| Control Surface | Mechanism Reviewed | Status | Verification Evidence |
|---|---|---|---|
| **Argument, Mode & Env Validation** | Rejects unknown flags, invalid `--mode`/`-Mode`, empty `USERPROFILE` / `HOME`, root/UNC/`..` paths, control chars | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `Path-08`, `Path-10`, `Guard-04`, `T11`, `T23` |
| **Root-to-Target Path Safety** | Component-by-component reparse/symlink walk (`Assert-NoReparseChain`, `assert_no_symlink_chain` + `pwd -P`) + canonical containment | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `Path-01`–`Path-05`, `Path-11`, `T10`, `T18`, `T24` |
| **Fail-Closed Source Enumeration** | Pre-flight `validate_package.py` + `MANIFEST.md` exact set parity (`Add-TreeMapping`, `map_tree` `P:`/`ERR:`/`DONE`) + per-file symlink/reparse check | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `PS-SOURCE-PARITY`, `SH-SOURCE-PARITY`, `T28`–`T30` |
| **Staged New-File Creation & Promotion** | Unique `.tmp.<id>` staging in `$destParent`, pre-promotion SHA-256 check, collision abort, `Move-Item`/`mv` promotion, `$CreatedFiles`/`CREATED_FILES` swap | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `PS-PARTIAL-NEW`, `SH-PARTIAL-NEW-STAGE`, `Fail-07`, `T21`, `T22` |
| **Staging Backup Isolation & Promotion** | Unique `.bak.<ts>.tmp.<id>` staging, collision abort, pre-promotion SHA-256 verification, promoted backup hash verification | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `PS-PARTIAL-BACKUP`, `PS-BACKUP-HASH`, `PS-BACKUP-PROMOTE-FAIL`, `PS-STAGING-COLLISION`, `SH-PARTIAL-BACKUP`, `SH-BACKUP-HASH`, `SH-BACKUP-PROMOTE-FAIL`, `SH-MID-BACKUP-COLLISION` |
| **Ownership-Gated Cleanup & Failure Reporting** | Cleans only run-owned non-reparse/non-symlink staging files; detects throw and silent non-deletion; preserves unsafe objects; logs `CLEANED_STAGING_BACKUP` only on confirmed absence | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `PS-CLEANUP-FAIL`, `PS-CLEANUP-SILENT-FAIL`, `PS-REPARSE-SWAP`, `SH-CLEANUP-FAIL`, `SH-CLEANUP-SILENT-FAIL`, `SH-SYMLINK-SWAP` |
| **Transaction Rollback & Protected Files** | `finally`/`trap` recovery output, deduplicated `CREATED_FILES`, verified backup pairs before `REPLACEMENT_STARTED`, byte-for-byte protection of `learning_index.md`, `learning_history.md`, `project_profiles.md` | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `PS-PARTIAL-REPLACE`, `PS-DUP-RECOVERY`, `SH-PARTIAL-REPLACE`, `SH-DUP-RECOVERY`, `Guard-02`, `T06`, `T13`, `T19`, `T20` |
| **Static Validator Contract (`V-12`)** | Comment-stripped structural & token enforcement + dangerous-pattern blocking in [scripts/validate_package.py](../../scripts/validate_package.py); complements (does not replace) runtime tests | `IMPLEMENTED`, `SOURCE-VERIFIED`, `RUNTIME-TESTED` | `test_29`, `test_33`–`test_36` |
| **CI Least Privilege & Hygiene** | Top-level `permissions: contents: read`, `timeout-minutes: 15`, `git diff --check 4b825dc... HEAD`, PS 5.1 AST check in [.github/workflows/ci.yml](../../.github/workflows/ci.yml) | `IMPLEMENTED`, `STATICALLY-REVIEWED`, `NOT-TESTED` *(on GitHub)* | Local git checks passed (`exit=0`); live runner `NOT-TESTED` |

---

## 2. Privacy, Integrity & Accepted Security Boundaries

- **Privacy & Secrets (`V-09`/`V-10`):** `0` credentials, API keys, OAuth tokens, `.env`/`.db`/`.jsonl` dumps, prohibited `.bak*` artifacts, or unintended local/personal paths (`validate_package.py` exit `0`). (`RUNTIME-TESTED`)
- **Protected Host State:** `11 / 11` `<GEMINI_CONFIG>` baseline SHA-256 prefixes match cleanly; untouched sibling workspace unmodified; local `HEAD` and `origin/main` unchanged at `0a18e49`. (`RUNTIME-TESTED`)
- **Accepted Risks (`ACCEPTED-RISK`):**
  1. **User-Space TOCTOU Window (`LOW`):** Check-to-write races cannot be eliminated atomically without kernel `O_NOFOLLOW` directory-FD APIs unavailable in portable shell/PS 5.1.
  2. **Rename Atomicity Limits (`INFO`):** `Move-Item`/`mv` are same-directory renames (parent-dir atomic in normal single-volume installs, not claimed as cross-filesystem/power-loss ACID transactions).
  3. **macOS Runtime & Privilege Constraints (`NOT-TESTED` / `ACCEPTED-RISK`):** macOS Bash 3.2 runtime is `NOT-TESTED` (`STATICALLY-REVIEWED` only); unprivileged Windows runs test NTFS junctions (`Path-05`, `PS-REPARSE-SWAP`) for `ReparsePoint` rejection rather than privileged file symlinks.

---

## 3. Post-v1.0.2 Security Addendum (2026-11-27 — `GLS-POST-V1.0.2-...-006`)

- **Published `8078a5c` Status:** Commit `8078a5c` (`v1.0.2`) passed GitHub Actions `linux-verify` & `windows-verify` (`Run 45964701145`, `CI-VERIFIED`).
- **Additional Post-`8078a5c` Local Hardening (Uncommitted):** Eliminated check-then-`cp` staging races in `install.sh` via exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"`, closed trailing-comment `V-12` bypasses in `validate_package.py` (`test_38`–`test_39`), added `macos-verify` to `.github/workflows/ci.yml` (`NOT-TESTED` on live runner until pushed), and in Phase 3.2 (`2026-11-28`) hardened `scripts/install.ps1` (`Get-PathObjectState`) against PS 5.1 `Test-Path` dangling-symlink bypasses (`39 / 39` Windows tests; file symlink `PARTIALLY TESTED` via unprivileged dangling junction + `Test-Path=$false`). See [POST_V1_0_2_SECURITY_REVIEW.md](./POST_V1_0_2_SECURITY_REVIEW.md) and [UPDATED_FINAL_SECURITY_REVIEW.md](./UPDATED_FINAL_SECURITY_REVIEW.md).
