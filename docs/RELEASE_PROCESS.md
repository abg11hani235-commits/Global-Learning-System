# Release Process & Integrity Verification

This document defines how Global Learning System releases are prepared, packaged, and checksum-verified without overclaiming cryptographic authenticity.

## 1. Pre-Release Gates

Before creating any Git release tag or draft:
1. Ensure working tree is clean (`git status`) and run [scripts/validate_package.py](../scripts/validate_package.py) (`errors=0, warnings=0`) plus [scripts/test_validate_package.py](../scripts/test_validate_package.py).
2. Run [scripts/test_installer.ps1](../scripts/test_installer.ps1) (Windows) and [scripts/test_installer.sh](../scripts/test_installer.sh) (POSIX) on the exact target commit, and verify GitHub Actions CI is green on the PR/branch before merging (see [VALIDATION_SUMMARY.md](./VALIDATION_SUMMARY.md)).
3. Confirm Layer 1 always-on size (`plugins/*/rules/AGENTS.md`) remains well under budget (`< 5,000 B`).

## 2. Explicit Release Assets & `SHA256SUMS.txt`

Checksums **must** be computed over an explicitly built archive asset that the maintainer builds locally from a clean commit and uploads directly to the GitHub Release (never over GitHub's auto-generated `Source code (zip)` or `Source code (tar.gz)` archives, which are not guaranteed byte-stable across time):

```bash
# Example: build an explicit deterministic archive from committed HEAD and compute SHA256SUMS.txt
VERSION="v1.0.3"
git archive --format=tar.gz --prefix="global-learning-system-${VERSION#v}/" -o "global-learning-system-${VERSION#v}.tar.gz" HEAD
sha256sum "global-learning-system-${VERSION#v}.tar.gz" > SHA256SUMS.txt
```

Upload both `global-learning-system-<version>.tar.gz` (or `.zip`) and `SHA256SUMS.txt` directly as release assets on the GitHub Release page.

### Verifying Downloaded Release Assets
```bash
# Linux / macOS
sha256sum -c SHA256SUMS.txt   # or: shasum -a 256 -c SHA256SUMS.txt
```
```powershell
# Windows (PowerShell 5.1+)
Get-FileHash .\global-learning-system-1.0.3.tar.gz -Algorithm SHA256
```

## 3. Integrity vs. Authenticity Boundary

> **Important:** **`SHA256SUMS.txt` checksums prove integrity (the downloaded asset matches the published digest bit-for-bit), NOT authenticity.** Anyone who can modify both the release asset and `SHA256SUMS.txt` (or compromise the repository account) can compute valid matching SHA-256 digests.

### Optional Future Authenticity Upgrades (`UNTESTED` / Not Implemented)
- **Signed Git Tags (`git tag -s`):** SSH or GPG signing of release tags linked to verified maintainer keys (`UNTESTED`).
- **Build Provenance / Artifact Attestations:** GitHub Artifact Attestations (`actions/attest-build-provenance`) or Sigstore `cosign` / `gh attestation verify` against OIDC runner identity (`UNTESTED`).

For vulnerability reporting and security boundaries, see [SECURITY.md](../SECURITY.md) and [THREAT_MODEL.md](./THREAT_MODEL.md).
