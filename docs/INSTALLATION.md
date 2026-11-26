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
|---|---|---|---|
| **Plugin Mode** (`--Mode plugin`, Default) | `2` plugins (`continuous-learning`, `engineering-guardrails`) + `4` standalone skills | `<GEMINI_CONFIG>/plugins/` + `<GEMINI_CONFIG>/skills/` | **Google Antigravity** (activates always-on `<user_rules>` + Policy D retrieval + all `5` skills). |
| **Skills-Only Mode** (`--Mode skills-only`) | All `5` `SKILL.md` directories only | `<TargetDir>/skills/` (or `<WORKSPACE>/.agents/skills`) | Lightweight setups or compatible `SKILL.md` tools (no automatic `plugins/*/rules/AGENTS.md` injection). |

> **Compatibility Caveat:** Support in third-party `AGENTS.md` / `SKILL.md` harnesses outside Google Antigravity is **unverified** unless tested in that specific tool; in Skills-Only Mode, you must manually merge rule invariants from `plugins/*/rules/AGENTS.md` into your tool's instructions if desired.

## 3. Windows Installation (`scripts/install.ps1`, PowerShell 5.1+)

1. **Preview safely (`-DryRun`, zero writes):**
   ```powershell
   .\scripts\install.ps1 -DryRun -Mode plugin
   ```
2. **Install interactively (prompts before replacing any modified non-personal file):**
   ```powershell
   .\scripts\install.ps1 -Mode plugin
   ```
3. **Optional flags:**
   - `-TargetDir <path>` to target a custom directory (traversal `..`, root drives, and symlink/reparse targets are rejected).
   - `-Yes` to auto-approve replacement of modified *non-personal* files (`SKILL.md`, `plugin.json`, `rules/AGENTS.md`) while **still** creating timestamped `.bak.<timestamp>` backups.

## 4. macOS / Linux Installation (`scripts/install.sh`)

> **Platform Notice:** `scripts/install.sh` was authored and statically audited on Windows and has **not** been runtime-tested on Linux or macOS (`UNTESTED`). Inspect and test with `--dry-run` against a temporary directory first.

```bash
bash ./scripts/install.sh --dry-run --mode plugin
```

## 5. Protected Personal Files & Conflict Safety
Both installers strictly protect:
- `learning_index.md`
- `learning_history.md`
- `project_profiles.md`

If any of these files already exists at the destination with different content, the installer **never overwrites it automatically** (even with `--Yes`). It leaves your personal file byte-for-byte intact and prints manual merge instructions. Existing unrecognized (`Unknown`) user files and directories are also preserved untouched.

## 6. Post-Install & Rollback
- Start a **new conversation/session** so Antigravity reloads `<user_rules>` and `<skills>` from disk.
- **Rollback:** Each installation prints an operation log listing newly created files and `<dest>.bak.<YYYYMMDD_HHMMSS>` backup pairs. To roll back, restore each `.bak` file over its destination and remove only files explicitly recorded as newly created during that run. Never recursively delete existing user directories.
