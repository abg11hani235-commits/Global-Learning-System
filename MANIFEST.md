# Package Manifest

Authoritative file inventory for **Global Learning System**. `scripts/validate_package.py` checks completeness and unexpected files against this manifest.

## Core Repository Files
- `README.md`
- `START_HERE.md`
- `LICENSE`
- `CONTRIBUTING.md`
- `CHANGELOG.md`
- `MANIFEST.md`
- `KNOWN_LIMITATIONS.md`
- `SECURITY.md`
- `SKILLS_CATALOG.md`
- `LEARNING_CATALOG.md`
- `PROMPTS_CATALOG.md`
- `.gitignore`
- `.gitattributes`
- `.github/workflows/ci.yml`

## Plugins (`2`)
- `plugins/continuous-learning/plugin.json`
- `plugins/continuous-learning/rules/AGENTS.md`
- `plugins/continuous-learning/skills/continuous-learning/SKILL.md`
- `plugins/continuous-learning/skills/continuous-learning/references/learning_index.md`
- `plugins/continuous-learning/skills/continuous-learning/references/learning_history.md`
- `plugins/continuous-learning/skills/continuous-learning/references/project_profiles.example.md`
- `plugins/engineering-guardrails/plugin.json`
- `plugins/engineering-guardrails/rules/AGENTS.md`

## Standalone Skills (`4`)
- `skills/nlp-span-coreference-qa/SKILL.md`
- `skills/windows-python-powershell-env/SKILL.md`
- `skills/ml-nlp-eval-integrity/SKILL.md`
- `skills/production-audit-and-security-boundaries/SKILL.md`

## Templates (`5`)
- `templates/learning_proposal.template.md`
- `templates/learning_index.template.md`
- `templates/learning_history.template.md`
- `templates/project_profiles.template.md`
- `templates/workspace_AGENTS.example.md`

## Prompt Library (`11`)
- `prompts/01-discovery/01-workspace-discovery.md`
- `prompts/01-discovery/02-environment-audit.md`
- `prompts/02-learning/03-lesson-extraction.md`
- `prompts/02-learning/04-approval-gated-update.md`
- `prompts/03-testing/05-retrieval-testing.md`
- `prompts/03-testing/06-cross-context-testing.md`
- `prompts/04-optimization/07-retrieval-optimization.md`
- `prompts/04-optimization/08-security-auditing.md`
- `prompts/05-release/09-repo-preparation.md`
- `prompts/05-release/10-github-release.md`
- `prompts/05-release/11-community-sharing.md`

## Experiments (`3`)
- `experiments/reports/lifecycle-and-governance-overview.md`
- `experiments/benchmarks/policy-d-ablation-metrics.md`
- `experiments/test-scenarios/sanitized-eval-prompts.md`

## Documentation (`8`)
- `docs/ARCHITECTURE.md`
- `docs/HOW_IT_WORKS.md`
- `docs/INSTALLATION.md`
- `docs/CUSTOMIZATION.md`
- `docs/RELEASE_PROCESS.md`
- `docs/SECURITY_REVIEW.md`
- `docs/THREAT_MODEL.md`
- `docs/VALIDATION_SUMMARY.md`

## Audit History Archive (`32`)
- `docs/audit-history/README.md`
- `docs/audit-history/NEXT_RELEASE_CLOSURE_REPORT.md`
- `docs/audit-history/FINAL_COMPLETION_REPORT.md`
- `docs/audit-history/FINAL_ENGINEERING_AUDIT.md`
- `docs/audit-history/FINAL_KNOWN_LIMITATIONS.md`
- `docs/audit-history/FINAL_PACKAGE_INVENTORY.md`
- `docs/audit-history/FINAL_RELEASE_READINESS.md`
- `docs/audit-history/FINAL_SECURITY_AUDIT.md`
- `docs/audit-history/FINAL_SECURITY_REVIEW.md`
- `docs/audit-history/FINAL_TEST_RESULTS.md`
- `docs/audit-history/PHASE_3_1_HARDENING_REPORT.md`
- `docs/audit-history/PHASE_3_2_SECURITY_CLOSURE_REPORT.md`
- `docs/audit-history/PHASE_3_IMPLEMENTATION_REPORT.md`
- `docs/audit-history/PHASE_4_6_1_CLOSEOUT_REPORT.md`
- `docs/audit-history/PHASE_4_6_1_TEST_RESULTS.md`
- `docs/audit-history/PHASE_4_6_POSIX_VERIFICATION_REPORT.md`
- `docs/audit-history/PHASE_4_6_TEST_RESULTS.md`
- `docs/audit-history/PHASE_4_7_1_ADVERSARIAL_AUDIT.md`
- `docs/audit-history/PHASE_4_7_1_TEST_RESULTS.md`
- `docs/audit-history/PHASE_4_7_RELEASE_READINESS.md`
- `docs/audit-history/PHASE_4_7_REMEDIATION_REPORT.md`
- `docs/audit-history/PHASE_4_7_TEST_RESULTS.md`
- `docs/audit-history/POST_PUBLICATION_REMEDIATION_REPORT.md`
- `docs/audit-history/POST_PUBLICATION_SECURITY_REVIEW.md`
- `docs/audit-history/POST_PUBLICATION_TEST_RESULTS.md`
- `docs/audit-history/POST_V1_0_2_CI_VERIFICATION.md`
- `docs/audit-history/POST_V1_0_2_ENGINEERING_AUDIT.md`
- `docs/audit-history/POST_V1_0_2_RELEASE_READINESS.md`
- `docs/audit-history/POST_V1_0_2_SECURITY_REVIEW.md`
- `docs/audit-history/POST_V1_0_2_TEST_RESULTS.md`
- `docs/audit-history/UPDATED_FINAL_ENGINEERING_AUDIT.md`
- `docs/audit-history/UPDATED_FINAL_SECURITY_REVIEW.md`

## Examples (`4`)
- `examples/README.md`
- `examples/sample_learning_proposal.md`
- `examples/learning_index.example.md`
- `examples/learning_history.example.md`

## Scripts (`6`)
- `scripts/validate_package.py`
- `scripts/test_validate_package.py`
- `scripts/test_installer.ps1`
- `scripts/test_installer.sh`
- `scripts/install.ps1`
- `scripts/install.sh`
