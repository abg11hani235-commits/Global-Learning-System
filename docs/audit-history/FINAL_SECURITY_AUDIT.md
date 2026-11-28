> Historical snapshot at commit `0a18e49 (v1.0.1)`. Superseded by [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Canonical security summary: [docs/SECURITY_REVIEW.md](../SECURITY_REVIEW.md).

# Final Security Audit — Global Learning System

- **Date:** 2026-11-27
- **Scope:** Full-package security review across [scripts/install.ps1](../../scripts/install.ps1), [scripts/install.sh](../../scripts/install.sh), [scripts/validate_package.py](../../scripts/validate_package.py), [MANIFEST.md](../../MANIFEST.md), plugins, skills, and documentation.
- **Classification Note:** Automated/manual security verification and negative/adversarial testing in isolated disposable directories only; **not** an external penetration test.

---

## 1. Threat Controls & Evidence Matrix

| Threat Vector | Windows (`install.ps1`) Control & Evidence | POSIX (`install.sh`) Control & Evidence | Validator (`validate_package.py`) |
|---|---|---|---|
| **1. Path traversal (`..`)** | `Resolve-SafeTargetDir` rejects `..` & root (`Path-08`) | `normalize_posix_abs` rejects `..` & root (`T11`) | `parse_manifest_paths` (`V-01`, `test_32`) + `V-06` (`test_19`) |
| **2. Symlink / junction attacks** | `Assert-NoReparseChain` root-to-dest (`Path-01`–`Path-05`) | `assert_no_symlink_chain` + `pwd -P` (`T10`) | `safe_walk_repo` (`V-11`, `test_28`) |
| **3. File type confusion** | Rejects `PSIsContainer` & non-file targets (`Path-11`) | Rejects `-L`, `-d`, `! -f` / FIFO (`T10`, `T18`, `T24`) | Rejects non-regular files (`V-11`) |
| **4. Unsafe temp dirs** | Tests only in `$env:TEMP` GUID dir; installer uses none | Tests in physical `$BASE_TMP` `mktemp -d`; installer uses none | `tempfile.TemporaryDirectory` in unit tests |
| **5. Backup collisions / symlinks** | Rejects pre-existing/junction `$backupPath` (`Fail-08`, `FIN-02`) | Rejects `[[ -e "$backup_path" \|\| -L "$backup_path" ]]` (`T16`) | Blocks `*.bak*` inside repo (`V-10`, `test_26`) |
| **6. Partial replacement & rollback** | `try/catch/finally` tracks created/backup pairs (`Fail-03`–`Fail-07`) | `trap EXIT/INT/TERM` tracks partial create & replace (`T12`–`T14`, `T21`, `T22`) | Static `V-12` requires `finally` / `trap` & blocks recursive delete |
| **7. Checksum validation** | SHA-256 verified pre/post backup & copy (`Fail-01`, `Fail-02`, `Fail-04`, `Fail-07`) | `sha256sum`/`shasum`/`python3`, 64-hex check (`T04`, `T14`, `T15`, `T20`, `T26`, `T27`) | N/A (read-only) |
| **8. Incomplete source map** | `validate_package.py` pre-flight (`L233`) + `Get-ChildItem` | Pre-flight + `P:`/`ERR:`/`DONE` + `MANIFEST.md` parity (`T28`–`T30`) | `V-01`–`V-04` (`test_02`, `test_07`) |
| **9. Malformed manifest** | Pre-flight `validate_package.py` | Pre-flight + `map_tree` manifest parity | `parse_manifest_paths` (`FIN-01`, `test_32`) |
| **10. Special filenames & quoting** | `-LiteralPath` + `''` PS escaping (`Path-06`, `Path-09`) | Double-quoted vars + `'\''` rollback escaping (`T08`, `T09`, `T11`) | URL-decode + balanced parens (`test_12`, `test_15`) |
| **11. Empty env / bad Python** | `USERPROFILE=""` (`Guard-04`); `sys.version_info >= (3,8)` | `HOME=""` (`T23`); Python `>= 3.8` check | `exit 2` on invalid root (`test_30`) |
| **12. User data / protected files** | `learning_index.md`, `learning_history.md`, `project_profiles.md` + unknown files (`Guard-02`, `Guard-03`) | Same `PROTECTED_FILES` + unknown files (`T06`, `T07`) | `V-07`–`V-08` require synthetic marker |
| **13. Privacy, secrets & leaks** | N/A | N/A | `V-09`/`V-10` (`test_25`, `test_27`, `test_31`) |

---

## 2. Residual Accepted Security Boundaries

1. **Shell/OS TOCTOU Window (`LOW`, Documented):** Shell `cp`/`mkdir` primitives cannot hold kernel `O_NOFOLLOW`/`openat2` directory file descriptors across check and write; risk requires a local actor racing writes inside `<GEMINI_CONFIG>` or the source repository.
2. **macOS Runtime Unverified (`UNTESTED`):** macOS symlink/BSD controls are verified by static inspection only (`POSIX-08`).
3. **Windows Unprivileged File Symlink Creation:** Standard Windows accounts test directory junctions (`Path-05`) rather than file symlinks; `install.ps1` inspects `FileAttributes.ReparsePoint` identically for both.
