---
name: production-audit-and-security-boundaries
description: >-
  Audit checklist for fail-closed sandboxes, uniform security boundaries,
  idempotent data ingestion, full-stack UI-to-API wiring, and repo/doc
  hygiene. Use when auditing or hardening apps, ingestion pipelines, or PRs.
---

# Production Audit, Security Boundaries & Wiring Checklist

## 1. Fail-Closed Isolation & Uniform Hardening
1. **No Host Control-Plane Mounts:** Never mount `/var/run/docker.sock` into application containers.
2. **Fail Closed:** Never silently fall back from container/namespace isolation to unisolated host subprocess or root (`UID 0`) execution when Docker or a sandbox worker is unavailable.
3. **Real OS Boundaries:** Treat Python AST validation as defense-in-depth only, never an OS security boundary; require separate non-root UID, read-only mounts, `--network none`, PID/RAM/timeout caps, and bounded stdout readers.
4. **Uniform Entrypoint Parity:**
   - Auth: bump `session_version` on password change; forbid hardcoded fallback JWT secrets; persist token revocation and brute-force rate limits outside process memory; keep `404`/`403` responses enumeration-safe.
   - Uploads/Files: enforce document page caps (e.g., PDFs) and real media header duration across *all* ingestion paths (not only microservice workers); validate served paths with `resolved.is_relative_to(storage_dir.resolve())`.
   - De-identification: scrub locale-specific formats as well as ASCII (e.g., Arabic-Indic digits `٠-٩` and spaced identifiers when handling Arabic/mixed text).

## 2. Idempotent Ingestion & Provenance
1. Never overwrite raw/collected corpora with blind `"w"` mode. Create timestamped pre-write backups, merge/deduplicate on primary keys, and store query/timestamp provenance.
2. Check external API default sort order (e.g., recency bias) and verify retrieved entity titles against hardcoded IDs before downstream ingestion.

## 3. End-to-End Wiring & Claims-vs-Reality Audits
1. **Trace Live User Flows:** Confirm interactive UI controls (search inputs, profile menus, exports, alerts) have live handlers reaching real backend logic rather than dead elements, unmounted components, or static demo fixtures. When editing frontend design tokens/fonts while a dev server (e.g., `next dev`) runs, clear stale `.next` cache if assets 404.
2. **No Silent Stubs:** Check modified paths for no-op `pass` stubs, `NotImplementedError`, and unused configuration keys.
3. **Repo & Doc Hygiene:** Before committing/pushing, inspect `git status` and `git ls-files` to block `.env`, `*.dump`, large media/binaries, and unrelated personal files; verify README test counts, file references, and demo flags match disk state.
