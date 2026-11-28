> Historical snapshot at commit `729c56b (pre-phase-1 baseline on 8078a5c)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Phase 3.2 Security Closure Report — Global Learning System (`v1.0.2`)

- **Date:** 2026-11-28
- **Audited Published Baseline:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58` (`branch: main`, `v1.0.2`)
- **Current State:** Local uncommitted Phase 3.2 + post-`8078a5c` remediation (`0` commits, pushes, or tags executed; `<GEMINI_CONFIG>` and sibling workspace untouched)
- **Classifications:** `FIXED`, `TESTED`, `PARTIALLY TESTED`, `UNTESTED`, `ACCEPTED RISK`

---

## 1. Executive Summary

Phase 3.2 closed a real Windows PowerShell 5.1 security gap in [scripts/install.ps1](../../scripts/install.ps1) where `Test-Path` was used as an existence gate before `Get-Item -Force` or new-file staging/promotion. In Windows PowerShell 5.1, `Test-Path` can return `$false` on dangling symbolic links, which could bypass reparse-point rejection in `Assert-NoReparseChain`, `Ensure-SafeDirectory`, destination creation (`L437`), promotion collision guards, and backup/cleanup verification.

`Get-PathObjectState` ([scripts/install.ps1 L45–89](../../scripts/install.ps1#L45-L89)) now combines `Test-Path`, `[System.IO.File]::GetAttributes($LiteralPath)` (checking Win32 `ReparsePoint` directly without following targets and failing closed on unexpected `MethodInvocationException` errors), and `Get-Item -LiteralPath ... -Force -ErrorAction Stop`. Five new isolated Windows PowerShell tests (`PS-DANGLING-DEST-SYMLINK`, `PS-DANGLING-ANCESTRY-LINK`, `PS-PARENT-JUNC`, `PS-REPARSE-SWAP-STAGING`, `PS-DEST-APPEARED-PROMOTE`) verify all requested scenarios, bringing total local test coverage to **`121` isolated tests (`39` PS + `43` POSIX + `39` Validator)** across **`88` manifest files**.

---

## 2. Findings & Remediation Table

| ID | Severity | Classification | File & Exact Lines | Root Cause & Remediation | Verification / Evidence |
|---|---|---|---|---|---|
| **`P32-01`** | `HIGH` | **`FIXED` / `PARTIALLY TESTED`** | [scripts/install.ps1 L45–89](../../scripts/install.ps1#L45-L89), [L121–133](../../scripts/install.ps1#L121-L133), [L213–249](../../scripts/install.ps1#L213-L249), [L437–510](../../scripts/install.ps1#L437-L510), [L551–599](../../scripts/install.ps1#L551-L599) | `Test-Path` returns `$false` in PS 5.1 on dangling symlinks, bypassing `ReparsePoint` checks. Replaced all existence/attribute gates with `Get-PathObjectState` calling `[System.IO.File]::GetAttributes` (failing closed on unexpected errors). | Real NTFS dangling ancestry junction (`PS-DANGLING-ANCESTRY-LINK`), leaf parent junction (`PS-PARENT-JUNC`), parent swap pre-promotion (`PS-REPARSE-SWAP-STAGING`), racing dest collision (`PS-DEST-APPEARED-PROMOTE`) **`TESTED`** (`39 / 39` PASS); privileged OS `mklink` file symlink requires `SeCreateSymbolicLinkPrivilege` so `PS-DANGLING-DEST-SYMLINK` ran real NTFS dangling junction + `Test-Path=$false` simulation (`PARTIALLY TESTED` on unprivileged local Windows; conditional `mklink` path ready for CI `windows-latest`) |
| **`P32-02`** | `MEDIUM` | **`FIXED` / `TESTED`** | [scripts/install.sh L376–401](../../scripts/install.sh#L376-L401), [L503–531](../../scripts/install.sh#L503-L531) | Pre-`mktemp` `${prefix}.tmp.$$.${RANDOM:-0}` staging had an avoidable check-then-`cp` race. Replaced with exclusive `mktemp "${prefix}.tmp.$$.XXXXXX"` + `-f && ! -L && ! -s` checks. | `SH-STAGING-FILE-COLLISION`, `SH-STAGING-SYMLINK-COLLISION`, `SH-PARTIAL-NEW-STAGE` (`43 / 43` WSL2 Ubuntu **`TESTED`**; macOS BSD `mktemp` **`UNTESTED`**) |
| **`P32-03`** | `MEDIUM` | **`FIXED` / `TESTED`** | [scripts/validate_package.py L774–892](../../scripts/validate_package.py#L774-L892) | `V-12` previously scanned raw/single-line text. Strengthened with `_strip_installer_comments` (strip `<#...#>`, `#` lines, trailing `#` outside quotes & `${...}`) + statement-anchored structural patterns. | `test_35`–`test_39` (`39 / 39` Windows & WSL2 **`TESTED`**) |
| **`P32-04`** | `LOW` | **`FIXED` / `UNTESTED`** *(CI)* | [.github/workflows/ci.yml L1–79](../../.github/workflows/ci.yml#L1-L79), [scripts/test_installer.sh L57, L444, L651](../../scripts/test_installer.sh#L57) | Prior `8078a5c` CI (`Run 45964701145`: `linux-verify` & `windows-verify` passed) omitted `macos-verify`. Added `macos-verify` (`runs-on: macos-latest`, `/bin/bash`, `timeout-minutes: 15`, `permissions: contents: read`, Python `3.12`) + `mktemp`/`env`/`${BASH:-bash}` test fixes. | Local `ci.yml` edits and `macos-verify` **`UNTESTED`** on GitHub runners until pushed; macOS runtime **`UNTESTED`** |
| **`P32-05`** | `LOW` | **`ACCEPTED RISK`** | [scripts/install.ps1](../../scripts/install.ps1), [scripts/install.sh](../../scripts/install.sh) | User-space PowerShell/POSIX shells cannot hold kernel `O_NOFOLLOW` directory file descriptors across check-to-write calls. | Residual kernel-level TOCTOU window documented honestly (**`ACCEPTED RISK`**) |

---

## 3. Platform, Runtime & Git Boundaries

- **Windows Runtime (`TESTED`):** Microsoft Windows 11 Pro (`PS 5.1`, `Python 3.12`) — `39 / 39` installer tests (`0` failed, `0` skipped), `39 / 39` validator tests, AST `0` errors, `validate_package.py` `88` files (`0` errors, `0` warnings).
- **Linux WSL2 Runtime (`TESTED`):** `Ubuntu 26.04.1 LTS` (`Bash 5.3.9`, `Python 3.14.4`) — `bash -n` `0` errors (`0` CRLF), `43 / 43` POSIX tests (`0` failed), `39 / 39` validator tests, `validate_package.py` `88` files (`0` errors, `0` warnings).
- **macOS (`UNTESTED`):** Runtime execution on Apple `/bin/bash` `3.2` and BSD tools remains **`UNTESTED`** (static review only locally; `macos-verify` awaits push).
- **GitHub Actions CI:** `8078a5c` (`Run 45964701145`: `linux-verify`, `windows-verify`) **`TESTED`** via remote CI before local updates; updated workflow (`macos-verify` + Phase 3.2 diff) **`UNTESTED`** on GitHub runners until pushed.
- **Host Integrity (`TESTED`):** `11 / 11` `<GEMINI_CONFIG>` hashes intact, sibling workspace untouched, `git diff --check` exit `0`, zero commits/pushes/tags created.
