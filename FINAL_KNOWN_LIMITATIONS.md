# Final Known Limitations — Global Learning System

- **Date:** 2026-11-27
- **Scope:** Authoritative summary of verified limits and untested boundaries for the `READY FOR RELEASE REVIEW WITH DOCUMENTED LIMITATIONS` candidate.

---

## 1. Untested Environments & Behaviors (`UNTESTED`)

1. **macOS Runtime Execution (`scripts/install.sh`):** Runtime execution on macOS (Apple `/bin/bash` `3.2.57`, BSD `cp`/`mkdir`/`stat`/`shasum`, and `/tmp` -> `/private/tmp` physical path checks) is **`UNTESTED`** because no macOS host or VM is available here. Bash `3.2` compatibility rests on static review only.
2. **Live Top-Level IDE Chat Windows:** Empirical retrieval benchmarks ran inside `self` subagents and `define_subagent` proxies rather than brand-new top-level IDE chat tabs ([docs/VALIDATION_SUMMARY.md](./docs/VALIDATION_SUMMARY.md)).
3. **Live Multi-Workspace IDE Switching:** Directory-scoped `AGENTS.md` switching across simultaneous open IDE windows was not tested at runtime.
4. **Third-Party Agent Harnesses:** Compatibility outside Google Antigravity depends on each tool's native `AGENTS.md` / `SKILL.md` implementation.

---

## 2. Technical & Operational Caveats

1. **Residual Shell TOCTOU Race Window (`LOW`):** Both `install.ps1` and `install.sh` inspect path chains before every write and `install.sh` validates `MANIFEST.md` parity in `map_tree`, but shell `cp`/`mkdir` primitives cannot prevent microsecond-level races if an untrusted local actor concurrently modifies `<GEMINI_CONFIG>` or the source repo.
2. **macOS Symlinked System Directories (`POSIX-08`):** `install.sh` intentionally rejects any symlinked path component (`assert_no_symlink_chain`), so macOS temporary targets must pass physical `/private/tmp/...` paths rather than `/tmp/...` (while `$HOME/.gemini/config` does not traverse `/tmp`).
3. **Backup Permission Metadata (`P461-03`):** `install.sh` omits `cp -p` for `.bak.*` backups of `.md`/`.json` files; byte integrity is enforced by SHA-256.
4. **Windows Unprivileged File Symlinks:** Standard unprivileged Windows accounts test directory junctions (`Path-05`) rather than file symlinks; `install.ps1` checks `ReparsePoint` identically on both.
5. **No Automated Archive Builder (Task I):** Repository ships as a `MANIFEST.md`-validated Git tree rather than a generated `.zip` or PyPI wheel.
6. **Incomplete Post-`P-GOV-001` `self` Regression & Context-Budget Eviction:** Documented in [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md#3-context-budget-eviction--compliance-dependencies).
