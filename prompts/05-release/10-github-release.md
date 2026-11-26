# Prompt 10: GitHub Release Checklist

- **Topic:** 9. GitHub release
- **Provenance:** `[Newly Adapted]`
- **Mode:** Approval-Gated Release

## Prompt
```text
With explicit user approval to publish to GitHub:
1. Verify `validate_package.py` and `test_validate_package.py` pass with exit code 0 after final edits.
2. Audit `git status` and `git ls-files` (or staged file list) to guarantee zero secrets, backups, or untracked personal files will be committed.
3. Verify README.md, LICENSE, CHANGELOG.md, and KNOWN_LIMITATIONS.md match disk state and make no unverified cross-platform or universal-100% claims.
4. Commit with a clear message, push only to the approved remote branch, and verify the remote tree matches the local manifest.
```
