> Historical snapshot at commit `8078a5c / 729c56b (v1.0.2 + baseline)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

# Post-v1.0.2 Test Results (`GLS-POST-V1.0.2-INDEPENDENT-VERIFICATION-AND-CLOSURE-006`)

- **Date:** 2026-11-27
- **Published Baseline:** `8078a5ce9dc11acf55b6347cf3080649dd8bde58` (`origin/main`)
- **Evidence Labels:** `IMPLEMENTED`, `SOURCE-VERIFIED`, `STATICALLY-REVIEWED`, `RUNTIME-TESTED`, `CI-VERIFIED`, `NOT-TESTED`, `ACCEPTED-RISK`

---

## 1. Local Post-Fix Execution Matrix

| Check / Suite | Environment & Versions | Exact Command | Exit Code | Counts (Pass / Fail / Skip) | Evidence Label |
|---|---|---|---:|---|---|
| **PS 5.1 AST Check** | Windows 11 Pro, Windows PowerShell `5.1` | `[System.Management.Automation.Language.Parser]::ParseFile(...)` on `install.ps1` & `test_installer.ps1` | `0` | `0` syntax errors (`2` files) | `RUNTIME-TESTED` |
| **Windows Installer Suite** | Windows 11 Pro, Windows PowerShell `5.1` | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts\test_installer.ps1` | `0` | `34 / 0 / 0` (`34` total) | `RUNTIME-TESTED` |
| **Validator Unit Suite (Win)** | Windows 11 Pro, Python `3.12` | `python.exe -B scripts\test_validate_package.py` | `0` | `39 / 0 / 0` (`15.264s`) | `RUNTIME-TESTED` |
| **Package Validator (Win)** | Windows 11 Pro, Python `3.12` | `python.exe -B scripts\validate_package.py --root .` | `0` | `85` files, `0` err, `0` warn | `RUNTIME-TESTED` |
| **Bash Syntax & CRLF** | WSL2 Ubuntu `26.04.1 LTS`, Bash `5.3.9` | `bash -n scripts/install.sh && bash -n scripts/test_installer.sh` | `0` | `0` syntax errors, `0` CRLF | `RUNTIME-TESTED` |
| **POSIX Installer Suite** | WSL2 Ubuntu `26.04.1 LTS`, Bash `5.3.9` | `bash /mnt/e/AOU/Skills/scripts/test_installer.sh` | `0` | `43 / 0 / 0` (`43` total) | `RUNTIME-TESTED` |
| **Validator Unit Suite (WSL2)** | WSL2 Ubuntu `26.04.1 LTS`, Python `3.14.4` | `python3 -B /mnt/e/AOU/Skills/scripts/test_validate_package.py` | `0` | `39 / 0 / 0` (`23.937s`) | `RUNTIME-TESTED` |
| **Package Validator (WSL2)** | WSL2 Ubuntu `26.04.1 LTS`, Python `3.14.4` | `python3 -B /mnt/e/AOU/Skills/scripts/validate_package.py --root /mnt/e/AOU/Skills` | `0` | `85` files, `0` err, `0` warn | `RUNTIME-TESTED` |
| **Repo, Manifest & `<GEMINI_CONFIG>` Integrity** | Windows + Git | Manifest parity (`85/85`), `15`-file payload, privacy/secret scan, `11/11` `<GEMINI_CONFIG>` hashes, `git diff --check` | `0` | `85 / 85` parity, `11 / 11` match | `RUNTIME-TESTED` |

- **Total Local Automated Isolated Tests:** `34` (PowerShell) + `43` (WSL2 POSIX) + `39` (Python validator, verified on both Windows and WSL2) = **`116` distinct tests PASS (`0` failed, `0` skipped)**.

---

## 2. Remote CI & Untested Environment Status

- **Published Commit `8078a5c` CI (`Run 45964701145`):** `linux-verify` (`140390493146`, `ubuntu-latest`) and `windows-verify` (`140390492851`, `windows-latest`) completed with `conclusion=success` (`CI-VERIFIED`). See [POST_V1_0_2_CI_VERIFICATION.md](./POST_V1_0_2_CI_VERIFICATION.md).
- **Updated Workflow + `macos-verify` (`local uncommitted`):** [.github/workflows/ci.yml](../../.github/workflows/ci.yml) is `IMPLEMENTED` / `STATICALLY-REVIEWED`, `NOT-TESTED` on live GitHub runners until committed and pushed.
- **macOS (`Bash 3.2` / BSD userland):** `NOT-TESTED` at runtime (`0` runs available locally; compatibility assessed as `STATICALLY-REVIEWED`).
