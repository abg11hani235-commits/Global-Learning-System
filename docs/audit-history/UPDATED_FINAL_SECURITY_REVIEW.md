> Historical snapshot at commit `729c56b (pre-phase-1 baseline on 8078a5c)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Updated Final Security Review — Global Learning System (`v1.0.2` + Phase 3.2)

- **Date:** 2026-11-28
- **Audited Published Baseline:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58` (`branch: main`, `v1.0.2`) + local uncommitted Phase 3.2 closure diff
- **Classifications:** `FIXED`, `TESTED`, `PARTIALLY TESTED`, `UNTESTED`, `ACCEPTED RISK`

---

## 1. Security Control Matrix

| Control Domain | Implementation & Exact Location | Local / CI Evidence Scope | Classification |
|---|---|---|---|
| **Dangling Symlink & Reparse Inspection (Windows)** | `Get-PathObjectState` ([scripts/install.ps1](../../scripts/install.ps1#L45-L89) `L45–89`) invokes `Test-Path`, Win32 `[System.IO.File]::GetAttributes`, and `Get-Item -Force -ErrorAction Stop` (unwrapping `MethodInvocationException`, failing closed on inconclusive inspection) across `Assert-NoReparseChain` (`L121–133`), `Ensure-SafeDirectory` (`L213–249`), source/dest/promotion (`L426–510`), backups (`L551–599`), and cleanup (`L91–119`) | Dangling ancestry junction (`PS-DANGLING-ANCESTRY-LINK`), leaf parent junction (`PS-PARENT-JUNC`), parent reparse swap (`PS-REPARSE-SWAP-STAGING`), dest promotion race (`PS-DEST-APPEARED-PROMOTE`) tested on real NTFS; `PS-DANGLING-DEST-SYMLINK` uses `mklink` when privileged and real dangling junction + `Test-Path=$false` fallback when unprivileged | **`FIXED` / `PARTIALLY TESTED`** |
| **Exclusive POSIX Staging & Symlink Checks (Bash)** | `mktemp "${prefix}.tmp.$$.XXXXXX"` + `-f && ! -L && ! -s` + pre-copy ownership ([scripts/install.sh](../../scripts/install.sh#L376-L401) `L376–401`, `L503–531`), `cleanup_staging_backup` (`L60–78`), `assert_no_symlink_chain` (`L174–225`) | `43 / 43` Linux WSL2 tests (`T01`–`T30`, `SH-PARTIAL-*`, `SH-CLEANUP-*`, `SH-SYMLINK-SWAP`, `SH-STAGING-*-COLLISION`); `8078a5c` `ubuntu-latest` Run `45964701145` passed pre-`mktemp` baseline; macOS BSD & Apple Bash `3.2` runtime unexecuted | **`FIXED` / `TESTED`** *(Linux)* / **`UNTESTED`** *(macOS)* |
| **Static Validator Contract (`V-01`–`V-13`)** | Comment-stripped `V-12` checks ([scripts/validate_package.py](../../scripts/validate_package.py#L774-L892) `L774–892`) + read-only manifest/reparse/Markdown/privacy/secret checks (`L97–773`) | `39 / 39` validator unit tests (`test_01`–`test_39`) passing on Windows `Python 3.12` & WSL2 `Python 3.14.4`; static checks do not replace runtime suites | **`FIXED` / `TESTED`** |
| **CI Least-Privilege & Cross-Platform Pipeline** | [.github/workflows/ci.yml](../../.github/workflows/ci.yml#L1-L79) (`permissions: contents: read`, `timeout-minutes: 15`, `linux-verify`, `windows-verify`, `macos-verify`) | `8078a5c` `linux-verify` & `windows-verify` passed remotely (Run `45964701145`); updated workflow with `macos-verify` not executed remotely until push | **`FIXED` / `UNTESTED`** *(updated workflow)* |
| **Protected User Data & Repo Hygiene** | `<GEMINI_CONFIG>` `11 / 11` SHA-256 baseline hashes verified; `0` secrets/PII; `0` `.env`/`.bak*`/DB artifacts; `88 / 88` manifest parity | Independently verified via `validate_package.py --root .` + Python parity/hash checks (`exit=0`) | **`TESTED`** |
| **Kernel Atomic TOCTOU Window** | User-space scripts lack `O_NOFOLLOW` directory FDs across check and write primitives; staging reduces window but does not claim kernel atomicity | Documented in [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md) & [PHASE_3_2_SECURITY_CLOSURE_REPORT.md](./PHASE_3_2_SECURITY_CLOSURE_REPORT.md) | **`ACCEPTED RISK`** |
