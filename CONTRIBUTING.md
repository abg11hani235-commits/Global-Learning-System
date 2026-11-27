# Contributing to Global Learning System

Contributions must follow the same **approval-gated, zero-leakage, read-only-validated** standards enforced by the system itself.

## 1. Privacy & Sanitization Rules (Mandatory)
Before opening a pull request or sharing a new skill, template, or prompt:
- Never include personal OS usernames or hardcoded home/drive paths (e.g., `/Users/<name>/...` or drive-letter user folders). Use `<GEMINI_CONFIG>` or `<WORKSPACE_ROOT>`.
- Never include real private repository names, internal URLs, credentials, `.env` files, `.bak.*` backups, database dumps, or personal `learning_history.md` / `project_profiles.md` rows.
- Label all worked examples clearly with `[SYNTHETIC EXAMPLE]`.

## 2. Schema & Size Requirements
- **Skills (`SKILL.md`):** Must contain valid YAML frontmatter (`name` matching folder name, non-empty `description`) and avoid duplicating generic instructions.
- **Rules (`AGENTS.md`):** Must stay below `24,000` bytes per file (`< 12,000` bytes combined warn threshold in `validate_package.py`; keep global plugin rules compact near `~4–5 KB` combined to protect startup context budgets).
- **Learning History:** Follow the 8-column schema (`Lesson ID | Date | Category | Problem | Root cause | Verified solution | Related Skill | Approval status`) and escape literal `|` inside cells.
- **Manifest:** Register every new file in [MANIFEST.md](./MANIFEST.md).

## 3. Required Local Checks Before Submitting
Run both commands and ensure exit code `0`:

```powershell
python .\scripts\validate_package.py
python .\scripts\test_validate_package.py
```
