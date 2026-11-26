---
name: continuous-learning
description: >-
  Approval-based continuous learning workflow for capturing verified lessons
  from user corrections, debugging sessions, and architectural fixes across
  projects. Use whenever a learning opportunity arises or at the start of a
  new project to review global lessons without auto-modifying configurations.
---

# Approval-Based Continuous Learning Workflow

## 1. Detect Learning Opportunities
Trigger analysis (not on routine edits) when:
- The user corrects code, approach, or assumptions.
- A failure reveals an underlying root cause and verified fix.
- A mistake recurs across turns or projects.
- A high-value reusable engineering practice is established.
- The user explicitly asks to learn from a session.

## 2. Analyze Before Proposing
Determine: (a) what happened, (b) incorrect assumption/action, (c) root cause,
(d) verified fix, (e) prevention mechanism, (f) scope (global vs. workspace),
and (g) whether an existing rule or skill already covers it.

## 3. Draft `learning_proposal.md` and STOP
Write or update `learning_proposal.md` containing:
- **A. Mistake Analysis:** problem, incorrect behavior, root cause, fix, generalizable lesson.
- **B. Proposed Changes:** Proposal ID, Target type (`Global Skill` / `Global Rule` / `Workspace Rule`), exact destination path, purpose, complete content or diff, location rationale, and affected files.
- **C. Expected Benefits** & **D. Risk Assessment** (conflicts, duplicates, side effects).

Then **STOP** without editing config files, and explicitly ask:
1. Which proposals do you approve?
2. Which proposals do you reject?
3. Do you want to edit any proposal before implementation?

## 4. Apply Approved Proposals Only & Verify
1. Back up any existing target file before modifying it (e.g., `<file>.bak.<timestamp>`).
2. Apply only explicitly approved proposals, preserving unrelated content.
3. Update `./references/learning_index.md` and `./references/learning_history.md` (as part of approved reference updates).
4. Verify on disk: confirm paths exist, read back contents, check scope, and verify no duplicate/contradictory rules remain.

## 5. New-Project Cross-Project Review
At the start of a new project:
1. Read `./references/learning_index.md` to identify relevant global skills/rules.
2. Inspect the new workspace architecture and local `AGENTS.md` / `GEMINI.md`.
3. Apply only applicable global lessons; never leak project-specific paths or schemas.
