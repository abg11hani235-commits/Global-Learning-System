# Security Policy

## 1. Supported Versions

Security fixes apply only to the current release line on `main` and the latest tagged release (`v1.0.x`). Historical audit and verification snapshots archived under [docs/audit-history/](./docs/audit-history/README.md) are unmaintained point-in-time records.

| Version / Branch | Support Status | Notes |
|---|---|---|
| `main` / latest `v1.0.x` | **Supported** | Active fixes and security updates |
| `< 1.0.2` / `docs/audit-history/` | Unsupported | Historical snapshots only |

## 2. Reporting a Vulnerability

Please report security issues privately using **GitHub Private Vulnerability Reporting only** (do **not** open public issues or send reports to personal email addresses):

- Open the repository **Security** tab -> **Advisories** -> **Report a vulnerability** (`https://github.com/abg11hani235-commits/Global-Learning-System/security/advisories/new`).
- *(Maintainer note: Private Vulnerability Reporting requires manual activation in GitHub repository settings; do not assume it is enabled unless verified in repository settings.)*

When submitting a report, please include:
1. Affected file(s), OS/shell environment, and exact commit SHA.
2. Minimal reproduction steps against an isolated/disposable target directory.
3. Expected vs. actual behavior and impact.

## 3. In-Scope Security Areas

- **Installer Path & Recovery Safety:** Traversal (`..`), UNC/root escapes, symlink/NTFS junction/dangling reparse-point bypasses, staging collisions, rollback errors, and violations of the protected personal files invariant (`learning_index.md`, `learning_history.md`, `project_profiles.md`) in [scripts/install.ps1](./scripts/install.ps1) and [scripts/install.sh](./scripts/install.sh).
- **Static Package Validator Bypasses:** Evasion of manifest parity, symlink checks, link/escape checks, comment stripping, privacy/secret scans, or `V-14` drift checks in [scripts/validate_package.py](./scripts/validate_package.py).
- **Prompt-Injection & Memory-Poisoning Provenance Bypasses:** Paths that coerce an agent into promoting untrusted repo/web/tool/skill content into `<GEMINI_CONFIG>` or Layer 1 rules without explicit tagging and user approval (see [docs/THREAT_MODEL.md](./docs/THREAT_MODEL.md)).

For consolidated current controls and accepted boundaries (such as shell user-space TOCTOU limits), see [docs/SECURITY_REVIEW.md](./docs/SECURITY_REVIEW.md) and [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md). For release checksum verification rules, see [docs/RELEASE_PROCESS.md](./docs/RELEASE_PROCESS.md).
