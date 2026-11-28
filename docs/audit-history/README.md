# Historical Audit & Verification Archive

This directory preserves historical engineering, security, readiness, and test snapshot reports moved from the repository root during Phase 1 cleanup.
Every archived file retains its original snapshot numbers and carries a banner pointing to the current sources of truth: [docs/VALIDATION_SUMMARY.md](../VALIDATION_SUMMARY.md) and [KNOWN_LIMITATIONS.md](../../KNOWN_LIMITATIONS.md).

## Archived Reports Index

| Report | Applies To (Commit / Epoch) | Purpose |
|---|---|---|
| [FINAL_COMPLETION_REPORT.md](./FINAL_COMPLETION_REPORT.md) | `3b71a56 / 0a18e49 (v1.0.0–v1.0.1)` | Pre-publication end-to-end completion report (`85`-test snapshot). |
| [FINAL_ENGINEERING_AUDIT.md](./FINAL_ENGINEERING_AUDIT.md) | `0a18e49 / 8078a5c (v1.0.1–v1.0.2)` | Release gate engineering audit with post-v1.0.2 addendum. |
| [FINAL_KNOWN_LIMITATIONS.md](./FINAL_KNOWN_LIMITATIONS.md) | `0a18e49 / 8078a5c (v1.0.1–v1.0.2)` | Historical known-limitations summary superseded by root `KNOWN_LIMITATIONS.md`. |
| [FINAL_PACKAGE_INVENTORY.md](./FINAL_PACKAGE_INVENTORY.md) | `0a18e49 (v1.0.1)` | Inventory of `74` manifest files at commit `0a18e49`. |
| [FINAL_RELEASE_READINESS.md](./FINAL_RELEASE_READINESS.md) | `3b71a56 / 0a18e49 / 8078a5c (v1.0.0–v1.0.2)` | Pre-publication release readiness gate with later addenda. |
| [FINAL_SECURITY_AUDIT.md](./FINAL_SECURITY_AUDIT.md) | `0a18e49 (v1.0.1)` | Pre-publication threat controls and evidence matrix (`Path-01`–`Path-11`). |
| [FINAL_SECURITY_REVIEW.md](./FINAL_SECURITY_REVIEW.md) | `0a18e49 / 8078a5c (v1.0.1–v1.0.2)` | Release gate security review with post-v1.0.2 addendum. |
| [FINAL_TEST_RESULTS.md](./FINAL_TEST_RESULTS.md) | `0a18e49 / 8078a5c (v1.0.1–v1.0.2)` | Pre-publication `85`-test log with Phase 5 `112`-test / `80`-file update. |
| [PHASE_3_1_HARDENING_REPORT.md](./PHASE_3_1_HARDENING_REPORT.md) | `pre-3b71a56 (v1.0.0 local hardening)` | Phase 3.1 installer and validator hardening report. |
| [PHASE_3_2_SECURITY_CLOSURE_REPORT.md](./PHASE_3_2_SECURITY_CLOSURE_REPORT.md) | `729c56b (pre-phase-1 baseline on 8078a5c)` | Phase 3.2 Windows dangling-symlink and `Get-PathObjectState` closure report. |
| [PHASE_3_IMPLEMENTATION_REPORT.md](./PHASE_3_IMPLEMENTATION_REPORT.md) | `pre-3b71a56 (v1.0.0 local build)` | Initial Phase 3 local packaging and retrieval-gate implementation report. |
| [PHASE_4_6_1_CLOSEOUT_REPORT.md](./PHASE_4_6_1_CLOSEOUT_REPORT.md) | `3b71a56 (v1.0.0 closeout)` | Phase 4.6.1 POSIX verification closeout and manifest audit report. |
| [PHASE_4_6_1_TEST_RESULTS.md](./PHASE_4_6_1_TEST_RESULTS.md) | `3b71a56 (v1.0.0 closeout tests)` | Phase 4.6.1 consolidated Windows, WSL2, and validator test log. |
| [PHASE_4_6_POSIX_VERIFICATION_REPORT.md](./PHASE_4_6_POSIX_VERIFICATION_REPORT.md) | `pre-3b71a56 (v1.0.0 POSIX verification)` | Phase 4.6 POSIX installer verification report on WSL2 Ubuntu. |
| [PHASE_4_6_TEST_RESULTS.md](./PHASE_4_6_TEST_RESULTS.md) | `pre-3b71a56 (v1.0.0 POSIX tests)` | Phase 4.6 baseline and post-remediation POSIX test results. |
| [PHASE_4_7_1_ADVERSARIAL_AUDIT.md](./PHASE_4_7_1_ADVERSARIAL_AUDIT.md) | `3b71a56 (v1.0.0 adversarial audit)` | Phase 4.7.1 adversarial audit of P461-02 and regression tests. |
| [PHASE_4_7_1_TEST_RESULTS.md](./PHASE_4_7_1_TEST_RESULTS.md) | `3b71a56 (v1.0.0 adversarial tests)` | Phase 4.7.1 adversarial audit test results. |
| [PHASE_4_7_RELEASE_READINESS.md](./PHASE_4_7_RELEASE_READINESS.md) | `3b71a56 (v1.0.0 readiness)` | Phase 4.7 release readiness and macOS verification plan. |
| [PHASE_4_7_REMEDIATION_REPORT.md](./PHASE_4_7_REMEDIATION_REPORT.md) | `3b71a56 (v1.0.0 remediation)` | Phase 4.7 remediation and installer security hardening report. |
| [PHASE_4_7_TEST_RESULTS.md](./PHASE_4_7_TEST_RESULTS.md) | `3b71a56 (v1.0.0 test log)` | Phase 4.7 test results and evidence log. |
| [POST_PUBLICATION_REMEDIATION_REPORT.md](./POST_PUBLICATION_REMEDIATION_REPORT.md) | `0a18e49 (post-v1.0.1 remediation)` | Post-publication remediation of `0a18e49` before `8078a5c`. |
| [POST_PUBLICATION_SECURITY_REVIEW.md](./POST_PUBLICATION_SECURITY_REVIEW.md) | `0a18e49 / 8078a5c (post-v1.0.1 / v1.0.2)` | Post-publication security review for `0a18e49` fixes. |
| [POST_PUBLICATION_TEST_RESULTS.md](./POST_PUBLICATION_TEST_RESULTS.md) | `0a18e49 / 8078a5c (post-v1.0.1 / v1.0.2)` | Post-publication `112`-test evidence log. |
| [POST_V1_0_2_CI_VERIFICATION.md](./POST_V1_0_2_CI_VERIFICATION.md) | `8078a5c / 729c56b (v1.0.2 + baseline)` | Inspection of GitHub Actions Run `45964701145` on `8078a5c` and local `macos-verify` addition. |
| [POST_V1_0_2_ENGINEERING_AUDIT.md](./POST_V1_0_2_ENGINEERING_AUDIT.md) | `8078a5c / 729c56b (v1.0.2 + baseline)` | Post-v1.0.2 engineering audit covering `mktemp` staging and inline-comment `V-12` fixes. |
| [POST_V1_0_2_RELEASE_READINESS.md](./POST_V1_0_2_RELEASE_READINESS.md) | `8078a5c / 729c56b (v1.0.2 + baseline)` | Post-v1.0.2 release readiness snapshot (`116` tests, `85` files). |
| [POST_V1_0_2_SECURITY_REVIEW.md](./POST_V1_0_2_SECURITY_REVIEW.md) | `8078a5c / 729c56b (v1.0.2 + baseline)` | Post-v1.0.2 security review of `mktemp` staging and `V-12` comment stripping. |
| [POST_V1_0_2_TEST_RESULTS.md](./POST_V1_0_2_TEST_RESULTS.md) | `8078a5c / 729c56b (v1.0.2 + baseline)` | Post-v1.0.2 `116`-test local results alongside `8078a5c` CI status. |
| [UPDATED_FINAL_ENGINEERING_AUDIT.md](./UPDATED_FINAL_ENGINEERING_AUDIT.md) | `729c56b (pre-phase-1 baseline on 8078a5c)` | Consolidated engineering audit prior to Phase 1 hygiene cleanup. |
| [UPDATED_FINAL_SECURITY_REVIEW.md](./UPDATED_FINAL_SECURITY_REVIEW.md) | `729c56b (pre-phase-1 baseline on 8078a5c)` | Consolidated security review prior to Phase 1 hygiene cleanup. |
