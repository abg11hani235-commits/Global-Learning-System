# Historical Audit & Verification Archive

This directory preserves **immutable historical snapshot reports** moved from the repository root during Phase 1 cleanup. Do **not** edit historical numbers; every archived report carries a banner pointing to the current sources of truth: [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md). Reports are grouped below by the release epoch they describe.

## v1.0.0 — Initial Release & Pre-Release Hardening (`pre-3b71a56` and `3b71a56`)

| Historical Snapshot Report | Snapshot Scope | Summary |
|---|---|---|
| [PHASE_3_IMPLEMENTATION_REPORT.md](./PHASE_3_IMPLEMENTATION_REPORT.md) | `pre-3b71a56` | Initial Phase 3 local packaging and Policy D retrieval-gate implementation report. |
| [PHASE_3_1_HARDENING_REPORT.md](./PHASE_3_1_HARDENING_REPORT.md) | `pre-3b71a56` | Phase 3.1 installer and validator hardening report. |
| [PHASE_4_6_POSIX_VERIFICATION_REPORT.md](./PHASE_4_6_POSIX_VERIFICATION_REPORT.md) | `pre-3b71a56` | Phase 4.6 POSIX installer verification report on WSL2 Ubuntu. |
| [PHASE_4_6_TEST_RESULTS.md](./PHASE_4_6_TEST_RESULTS.md) | `pre-3b71a56` | Phase 4.6 baseline and post-remediation POSIX test results. |
| [PHASE_4_6_1_CLOSEOUT_REPORT.md](./PHASE_4_6_1_CLOSEOUT_REPORT.md) | `3b71a56` | Phase 4.6.1 POSIX verification closeout and manifest audit report. |
| [PHASE_4_6_1_TEST_RESULTS.md](./PHASE_4_6_1_TEST_RESULTS.md) | `3b71a56` | Phase 4.6.1 consolidated Windows, WSL2, and validator test log. |
| [PHASE_4_7_REMEDIATION_REPORT.md](./PHASE_4_7_REMEDIATION_REPORT.md) | `3b71a56` | Phase 4.7 remediation and installer security hardening report. |
| [PHASE_4_7_TEST_RESULTS.md](./PHASE_4_7_TEST_RESULTS.md) | `3b71a56` | Phase 4.7 test results and evidence log. |
| [PHASE_4_7_RELEASE_READINESS.md](./PHASE_4_7_RELEASE_READINESS.md) | `3b71a56` | Phase 4.7 release readiness and macOS verification plan. |
| [PHASE_4_7_1_ADVERSARIAL_AUDIT.md](./PHASE_4_7_1_ADVERSARIAL_AUDIT.md) | `3b71a56` | Phase 4.7.1 adversarial audit of `P461-02` and regression tests. |
| [PHASE_4_7_1_TEST_RESULTS.md](./PHASE_4_7_1_TEST_RESULTS.md) | `3b71a56` | Phase 4.7.1 adversarial audit test results. |

## v1.0.1 — Hardening Publication & Immediate Post-Publication (`0a18e49`)

| Historical Snapshot Report | Snapshot Scope | Summary |
|---|---|---|
| [FINAL_COMPLETION_REPORT.md](./FINAL_COMPLETION_REPORT.md) | `3b71a56 / 0a18e49` | Pre-publication end-to-end completion report (`85`-test snapshot). |
| [FINAL_PACKAGE_INVENTORY.md](./FINAL_PACKAGE_INVENTORY.md) | `0a18e49` | Inventory of `74` manifest files at commit `0a18e49`. |
| [FINAL_SECURITY_AUDIT.md](./FINAL_SECURITY_AUDIT.md) | `0a18e49` | Pre-publication threat controls and evidence matrix (`Path-01`–`Path-11`). |
| [POST_PUBLICATION_REMEDIATION_REPORT.md](./POST_PUBLICATION_REMEDIATION_REPORT.md) | `0a18e49` | Post-publication remediation of `0a18e49` prior to `8078a5c`. |

## v1.0.2 — Installer Transaction Hardening & First CI Run (`8078a5c`)

| Historical Snapshot Report | Snapshot Scope | Summary |
|---|---|---|
| [FINAL_ENGINEERING_AUDIT.md](./FINAL_ENGINEERING_AUDIT.md) | `0a18e49 / 8078a5c` | Release gate engineering audit with post-v1.0.2 addendum. |
| [FINAL_KNOWN_LIMITATIONS.md](./FINAL_KNOWN_LIMITATIONS.md) | `0a18e49 / 8078a5c` | Historical limitations summary superseded by root `KNOWN_LIMITATIONS.md`. |
| [FINAL_RELEASE_READINESS.md](./FINAL_RELEASE_READINESS.md) | `3b71a56 / 0a18e49 / 8078a5c` | Pre-publication release readiness gate with later addenda. |
| [FINAL_SECURITY_REVIEW.md](./FINAL_SECURITY_REVIEW.md) | `0a18e49 / 8078a5c` | Release gate security review with post-v1.0.2 addendum. |
| [FINAL_TEST_RESULTS.md](./FINAL_TEST_RESULTS.md) | `0a18e49 / 8078a5c` | Pre-publication `85`-test log with Phase 5 `112`-test / `80`-file update. |
| [POST_PUBLICATION_SECURITY_REVIEW.md](./POST_PUBLICATION_SECURITY_REVIEW.md) | `0a18e49 / 8078a5c` | Post-publication security review for `0a18e49` / `8078a5c` fixes. |
| [POST_PUBLICATION_TEST_RESULTS.md](./POST_PUBLICATION_TEST_RESULTS.md) | `0a18e49 / 8078a5c` | Post-publication `112`-test evidence log. |

## Post-v1.0.2 / Next-Release Unreleased Branch (`729c56b`, `3b12dc5`, `GLS-NEXT-RELEASE-CLOSURE-007`)

| Report | Snapshot Scope | Summary |
|---|---|---|
| [POST_V1_0_2_CI_VERIFICATION.md](./POST_V1_0_2_CI_VERIFICATION.md) | `8078a5c / 729c56b` | Inspection of GitHub Actions Run `45964701145` on `8078a5c` and local `macos-verify` addition. |
| [POST_V1_0_2_ENGINEERING_AUDIT.md](./POST_V1_0_2_ENGINEERING_AUDIT.md) | `8078a5c / 729c56b` | Post-v1.0.2 audit covering `mktemp` staging and inline-comment `V-12` fixes. |
| [POST_V1_0_2_RELEASE_READINESS.md](./POST_V1_0_2_RELEASE_READINESS.md) | `8078a5c / 729c56b` | Post-v1.0.2 release readiness snapshot (`116` tests, `85` files). |
| [POST_V1_0_2_SECURITY_REVIEW.md](./POST_V1_0_2_SECURITY_REVIEW.md) | `8078a5c / 729c56b` | Post-v1.0.2 security review of `mktemp` staging and `V-12` comment stripping. |
| [POST_V1_0_2_TEST_RESULTS.md](./POST_V1_0_2_TEST_RESULTS.md) | `8078a5c / 729c56b` | Post-v1.0.2 `116`-test local results alongside `8078a5c` CI status. |
| [PHASE_3_2_SECURITY_CLOSURE_REPORT.md](./PHASE_3_2_SECURITY_CLOSURE_REPORT.md) | `729c56b` | Phase 3.2 Windows dangling-symlink and `Get-PathObjectState` closure report. |
| [UPDATED_FINAL_ENGINEERING_AUDIT.md](./UPDATED_FINAL_ENGINEERING_AUDIT.md) | `729c56b` | Consolidated engineering audit prior to Phase 1 hygiene cleanup. |
| [UPDATED_FINAL_SECURITY_REVIEW.md](./UPDATED_FINAL_SECURITY_REVIEW.md) | `729c56b` | Consolidated security review prior to Phase 1 hygiene cleanup. |
| [NEXT_RELEASE_CLOSURE_REPORT.md](./NEXT_RELEASE_CLOSURE_REPORT.md) | `3b12dc5 + working tree` (`2026-12-13`) | Final release-closure evidence report for `GLS-NEXT-RELEASE-CLOSURE-007` (pending macOS & PR CI execution). |
