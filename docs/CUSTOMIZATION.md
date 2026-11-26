# Customization & Extension Guide

## 1. Adding a New Global Skill
1. Create `skills/<skill-name>/SKILL.md` with lowercase hyphenated `name` and clear third-person `description` frontmatter.
2. Add a concise domain-routing row and registry entry in `learning_index.md` (`L-00X`).
3. If using `engineering-guardrails/rules/AGENTS.md`, keep its skill list synchronized and verify total `AGENTS.md` byte counts stay well under `24,000` bytes (`< 4–12 KB` recommended).
4. Add the new path to [MANIFEST.md](../MANIFEST.md) and run `python ./scripts/validate_package.py`.

## 2. Keeping Project Rules Isolated (Layer 3)
- Place repository-specific paths, dataset freeze rules, and test caveats inside `<WORKSPACE_ROOT>/AGENTS.md` (see [workspace_AGENTS.example.md](../templates/workspace_AGENTS.example.md)).
- Never copy project-specific paths, schemas, or credentials into global `plugins/*/rules/AGENTS.md` or global `skills/*/SKILL.md`.
- If you maintain a local `project_profiles.md` alongside `learning_index.md`, follow [project_profiles.template.md](../templates/project_profiles.template.md) and load only the section matching your active workspace.

## 3. Migrating from 5-Column to 8-Column Learning History
Legacy local setups used a 5-column `learning_history.md` table (`Date | Scope | Proposal / Target | Status | Summary`). This public release upgrades to an **8-column schema**:

`| Lesson ID | Date | Category | Problem | Root cause | Verified solution | Related Skill | Approval status |`

- **Not Backward-Compatible Without Migration:** Do not append 8-column rows directly onto a 5-column Markdown table.
- **Safe Local Migration:**
  1. Back up or rename your existing 5-column file to `learning_history.legacy.md`.
  2. Copy [learning_history.template.md](../templates/learning_history.template.md) to `learning_history.md` (or convert historical rows manually by mapping `Scope` -> `Category`, `Proposal / Target` -> `Lesson ID` / `Related Skill`, `Status` -> `Approval status`, and splitting `Summary` -> `Problem` / `Root cause` / `Verified solution`).
  3. Escape any literal `|` characters inside table cells so column counts remain uniform.
