# Installation Guide

## 1. Prerequisites & `<GEMINI_CONFIG>` Resolution

Before installing, verify your target customization directory (`<GEMINI_CONFIG>`):

- **Windows:** `%USERPROFILE%\.gemini\config`
- **macOS / Linux:** `$HOME/.gemini/config`

Always run the read-only package validator from the repository root first:

```powershell
python .\scripts\validate_package.py
```

## 2. Plugin Mode vs. Skills-Only Mode

| Mode | Installs What | Target Location | Best For |
| --- | --- | --- | --- |
| **Plugin Mode** (`-Mode plugin` / `--mode plugin`, Default) | `2` plugins (`continuous-learning`, `engineering-guardrails`) + `4` standalone skills | `<GEMINI_CONFIG>/plugins/` + `<GEMINI_CONFIG>/skills/` | **Google Antigravity** (activates always-on `<user_rules>` + Policy D retrieval + all `5` skills). |
| **Skills-Only Mode** (`-Mode skills-only` / `--mode skills-only`) | All `5` `SKILL.md` directories only | `<TargetDir>/skills/` (pass `-TargetDir <WORKSPACE>/.agents` to create `<WORKSPACE>/.agents/skills/`) | Lightweight setups or compatible `SKILL.md` tools (no automatic `plugins/*/rules/AGENTS.md` injection). |

> **Compatibility & Path Caveat:** Support in third-party `AGENTS.md` / `SKILL.md` harnesses outside Google Antigravity is **unverified** unless tested in that specific tool. In **Skills-Only Mode**, `learning_index.md` and `continuous-learning/SKILL.md` are installed under `<TargetDir>/skills/continuous-learning/` (not `plugins/continuous-learning/`), so if you manually merge rule invariants from `plugins/*/rules/AGENTS.md`, update the `learning_index.md` path accordingly.

## 3. Windows Installation (`scripts/install.ps1`, PowerShell 5.1+)

1. **Preview safely (`-DryRun`, zero writes):**

   ```powershell
   .\scripts\install.ps1 -DryRun -Mode plugin
   ```

2. **Install interactively (prompts before replacing any modified non-personal file):**

   ```powershell
   .\scripts\install.ps1 -Mode plugin
   ```

3. **Path-Safety Guarantees (`install.ps1`):**
   - Rejects UNC paths (`\\server\share`), `..` traversal, and drive/filesystem roots.
   - Inspects **every existing path component** from the filesystem root down to `-TargetDir` and re-verifies every destination parent directory immediately before writing (rejecting symbolic links, NTFS junctions, and Windows reparse points at any depth).
   - Verifies canonical containment inside `-TargetDir` and checks existing destination files for reparse points before comparing or writing.
4. **Optional flags:**
   - `-TargetDir <path>` to target a custom directory.
   - `-Yes` to auto-approve replacement of modified *non-personal* files (`SKILL.md`, `plugin.json`, `rules/AGENTS.md`) while **still** creating hash-verified timestamped `.bak.<timestamp>` backups.

## 4. Linux / macOS Installation (`scripts/install.sh`)

> **Platform Status (2026-11-27):**
>
> - **Linux (WSL2 Ubuntu `26.04.1 LTS` & GitHub Actions `ubuntu-latest` at `8078a5c`):** Runtime verified (`43 / 43` isolated local tests in `scripts/test_installer.sh`; `41 / 41` CI-verified on `8078a5c`).
> - **macOS:** Runtime **`UNTESTED`** (`macos-verify` added to `.github/workflows/ci.yml` awaiting push); **macOS Bash `3.2` compatibility rests on static review only** until the runner completes. Inspect and test with `--dry-run` against an isolated directory first.

- **Pure-POSIX Component Inspection:** Avoids GNU-only `realpath` / `readlink -f` flags; walks every component from `/` down to the destination rejecting symlinks and comparing physical `pwd -P` resolution.
- **macOS `/tmp` Symlink Note:** On macOS, `/tmp` is a symlink to `/private/tmp`; `install.sh` fails closed on symlinked path components, so macOS temporary-directory tests should target `/private/tmp/...` or `$HOME/...`.

```bash
bash ./scripts/install.sh --dry-run --mode plugin
```

## 5. Protected Personal Files & Conflict Safety

Both installers strictly protect:

- `learning_index.md`
- `learning_history.md`
- `project_profiles.md`

If any of these files already exists at the destination with different content, the installer **never overwrites it automatically** (even with `-Yes` / `--yes`). It leaves your personal file byte-for-byte intact and prints manual merge instructions. Existing unrecognized (`Unknown`) user files and directories are also preserved untouched.

## 6. Transaction Log & Failure-Safe Rollback

- Every created file and verified backup pair is recorded immediately during installation.
- Centralized `finally` (`install.ps1`) and `trap` (`install.sh` on `EXIT`/`INT`/`TERM`) handlers emit a complete transaction and recovery report even if an I/O error, hash mismatch, or interruption occurs mid-run.
- **Strict Rollback Scope:** Rollback commands restore only `.bak.<YYYYMMDD_HHMMSS>` backups and remove only files proven to have been created during the current run—never pre-existing files, unknown files, protected personal files, or pre-existing directories (no recursive directory deletion).
- Start a **new conversation/session** after installation so Antigravity reloads `<user_rules>` and `<skills>` from disk.
