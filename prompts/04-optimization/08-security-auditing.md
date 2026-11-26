# Prompt 08: Security Boundary & Repo Hygiene Audit

- **Topic:** 7. Security auditing
- **Provenance:** `[Historical-Derived]` (adapted from Task 1C / T6 / T11 audits)
- **Mode:** Strictly Read-Only

## Prompt
```text
In strictly READ-ONLY mode, perform a production security boundary and hygiene audit of <WORKSPACE_ROOT>:
1. Resolve <GEMINI_CONFIG> and read <GEMINI_CONFIG>/skills/production-audit-and-security-boundaries/SKILL.md.
2. Audit container/sandbox execution (no /var/run/docker.sock, fail closed when isolation is unavailable, non-root UID, read-only mounts, network/PID/RAM limits).
3. Audit auth/upload/PII parity across all sibling entrypoints (session_version bumps, no hardcoded JWT fallbacks, canonical path containment, locale-aware PII scrubbing).
4. Audit data ingestion for timestamped pre-write backups and primary-key merges (no blind "w" overwrites), and check git status/ls-files for .env, dumps, or personal files.
```
