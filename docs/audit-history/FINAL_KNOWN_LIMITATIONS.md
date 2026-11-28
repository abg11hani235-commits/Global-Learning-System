> Historical snapshot at commit `0a18e49 / 8078a5c (v1.0.1–v1.0.2)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical limitations file: [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Final Known Limitations — Global Learning System

- **Date:** 2026-11-27
- **Scope:** Authoritative summary of verified limits and untested boundaries for the `READY FOR RELEASE REVIEW WITH DOCUMENTED LIMITATIONS` candidate.

---

## 1. Untested Environments & Behaviors (`UNTESTED`)

1. **macOS Runtime Execution (`scripts/install.sh`):** Runtime execution on macOS (Apple `/bin/bash` `3.2.57`, BSD `cp`/`mkdir`/`stat`/`shasum`, and `/tmp` -> `/private/tmp` physical path checks) is **`UNTESTED`** because no macOS host or VM is available here. Bash `3.2` compatibility rests on static review only.
2. **Live Top-Level IDE Chat Windows:** Empirical retrieval benchmarks ran inside `self` subagents and `define_subagent` proxies rather than brand-new top-level IDE chat tabs ([docs/VALIDATION_SUMMARY.md](../../docs/VALIDATION_SUMMARY.md)).
3. **Live Multi-Workspace IDE Switching:** Directory-scoped `AGENTS.md` switching across simultaneous open IDE windows was not tested at runtime.
4. **Third-Party Agent Harnesses:** Compatibility outside Google Antigravity depends on each tool's native `AGENTS.md` / `SKILL.md` implementation.

---

## 2. Technical & Operational Caveats

1. **Residual Shell TOCTOU Race Window (`LOW`):** Both `install.ps1` and `install.sh` inspect path chains before every write and `install.sh` validates `MANIFEST.md` parity in `map_tree`, but shell `cp`/`mkdir` primitives cannot prevent microsecond-level races if an untrusted local actor concurrently modifies `<GEMINI_CONFIG>` or the source repo.
2. **macOS Symlinked System Directories (`POSIX-08`):** `install.sh` intentionally rejects any symlinked path component (`assert_no_symlink_chain`), so macOS temporary targets must pass physical `/private/tmp/...` paths rather than `/tmp/...` (while `$HOME/.gemini/config` does not traverse `/tmp`).
3. **Backup Permission Metadata (`P461-03`):** `install.sh` omits `cp -p` for `.bak.*` backups of `.md`/`.json` files; byte integrity is enforced by SHA-256.
4. **Windows Unprivileged File Symlinks:** Standard unprivileged Windows accounts test directory junctions (`Path-05`) rather than file symlinks; `install.ps1` checks `ReparsePoint` identically on both.
5. **No Automated Archive Builder (Task I):** Repository ships as a `MANIFEST.md`-validated Git tree rather than a generated `.zip` or PyPI wheel.
6. **Incomplete Post-`P-GOV-001` `self` Regression & Context-Budget Eviction:** Documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md#3-context-budget-eviction--compliance-dependencies).

---

## 3. Final Release Gate Additions (2026-11-27 — `GLS-FINAL-ENGINEERING-COMPLETION-005`)

1. **GitHub Actions CI Live Execution (`NOT-TESTED`):** [.github/workflows/ci.yml](../../.github/workflows/ci.yml) (`permissions: contents: read`, `timeout-minutes: 15`) is `IMPLEMENTED` and `STATICALLY-REVIEWED`, but live runner execution on GitHub has not occurred yet because local changes await maintainer commit/push approval.
2. **Pre-Copy Staging Collision in `scripts/install.sh` (`STATICALLY-REVIEWED`):** Pre-copy `${backup_path}.tmp.$$.${RANDOM:-0}` / `${dest}.tmp.$$.${RANDOM:-0}` collision checks (`[[ -e ... || -L ... ]]`) rely on static review (`$$` + `$RANDOM` are chosen at runtime), whereas mid-staging destination backup collision (`SH-MID-BACKUP-COLLISION`) and Windows staging-path collision (`PS-STAGING-COLLISION`) are `RUNTIME-TESTED`.
3. **Rename Atomicity Scope (`ACCEPTED-RISK`):** Same-directory `Move-Item` / `mv` promotions require target parents to remain on the same filesystem without hostile concurrent races; cross-filesystem or power-loss fsync transactions are out of scope for shell installers.
4. **Evidence Taxonomy Distinction:** Static validator assertions (`V-12`, comment-stripped in [scripts/validate_package.py](../../scripts/validate_package.py)) verify structural presence (`STATICALLY-REVIEWED`); transaction correctness is evidenced separately by `34` PowerShell and `41` POSIX isolated runtime tests (`RUNTIME-TESTED`).

---

## 4. Post-v1.0.2 Publication Updates (`GLS-POST-V1.0.2-...-006` — 2026-11-27)

1. **GitHub Actions Runner Baseline Updated:** Prior `linux-verify` & `windows-verify` CI status became `CI-VERIFIED` on commit `8078a5c` (Run `45964701145`). Newly added `macos-verify` in [.github/workflows/ci.yml](../../.github/workflows/ci.yml) remains `NOT-TESTED` until pushed; see [POST_V1_0_2_CI_VERIFICATION.md](./POST_V1_0_2_CI_VERIFICATION.md).
2. **`install.sh` Staging Hardened Beyond Section 3 #2:** Replaced `${prefix}.tmp.$$.${RANDOM:-0}` check-then-`cp` with exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"` + `-f && ! -L && ! -s` checks (`SH-STAGING-FILE-COLLISION`, `SH-STAGING-SYMLINK-COLLISION`, `RUNTIME-TESTED` on WSL2 `43 / 43`). Post-`mktemp` shell `cp`/`mv` TOCTOU remains `ACCEPTED-RISK`.
3. **Inline Comment Bypass Closed (`V-12`):** `_strip_installer_comments` now strips trailing inline `#` comments outside quotes and `${...}` (`test_38`–`test_39`, `39 / 39` `RUNTIME-TESTED`).
