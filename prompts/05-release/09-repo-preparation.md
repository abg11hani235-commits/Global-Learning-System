# Prompt 09: Repository Preparation & Sanitization Audit

- **Topic:** 8. Repository preparation
- **Provenance:** `[Newly Adapted]`
- **Mode:** Local Verification (No Git Push)

## Prompt
```text
Prepare the Global Learning System repository locally before initializing Git or publishing:
1. Verify all files match MANIFEST.md with zero unexpected backups (*.bak.*), .env files, databases, or third-party skills.
2. Run `python ./scripts/validate_package.py` and `python ./scripts/test_validate_package.py` and confirm exit code 0 on both.
3. Run `.\scripts\install.ps1 -DryRun -Mode plugin` (or `--dry-run` on POSIX) against an isolated temporary target directory and inspect the operation log.
4. Review every report and doc for personal paths, private repository names, or unverified claims, then STOP before running any git init/commit/push commands.
```
