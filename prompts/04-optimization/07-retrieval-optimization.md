# Prompt 07: Retrieval Governance Optimization

- **Topic:** 6. Retrieval optimization
- **Provenance:** `[Historical-Derived]` (adapted from Phase 4 Policy A->D ablation)
- **Mode:** Read-Only Diagnosis -> Proposal Gate

## Prompt
```text
Diagnose why an agent missed a relevant skill or loaded an irrelevant skill during recent tasks:
1. Measure startup <skills> truncation (which skills appear only in the context-budget-excluded list).
2. Check transcripts for three common failure modes:
   (a) Repo-targeted file searches jumping past learning_index.md,
   (b) Budget-evicted skills missing from <skills> descriptions,
   (c) Always-on rule summaries acting as false-sufficiency shortcuts over full SKILL.md checklists.
3. Test candidate rule refinements in isolated read-only subagents against both missed domain prompts and out-of-domain controls.
4. Draft a learning_proposal.md diff for engineering-guardrails/rules/AGENTS.md and STOP for approval before editing.
```
