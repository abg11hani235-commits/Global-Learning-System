# Prompt 03: Lesson Extraction from Corrections or Audits

- **Topic:** 2. Learning and lesson extraction
- **Provenance:** `[Historical-Derived]` (adapted from retrospective & lifecycle sessions)
- **Mode:** Analysis & Draft Only (Do NOT modify global configs)

## Prompt
```text
Analyze the recurring failure or user correction from this session without modifying any files under <GEMINI_CONFIG> or workspace AGENTS.md:
1. Identify: (a) what happened, (b) the incorrect assumption, (c) the empirical root cause, (d) the verified fix, and (e) whether the lesson is globally reusable or strictly project-specific.
2. Read <GEMINI_CONFIG>/plugins/continuous-learning/skills/continuous-learning/references/learning_index.md and any matching SKILL.md to confirm whether existing rules or skills already cover this lesson.
3. Draft a complete learning_proposal.md following templates/learning_proposal.template.md, then STOP and ask which proposals I approve, reject, or want edited.
```
