# Prompt 01: Workspace Discovery & Setup

- **Topic:** 1. Discovery and setup
- **Provenance:** `[Newly Adapted]`
- **Mode:** Strictly Read-Only

## Prompt
```text
In strictly READ-ONLY mode (do NOT create, edit, or delete any files), inspect <WORKSPACE_ROOT> and your global customization setup:
1. Resolve <GEMINI_CONFIG> (%USERPROFILE%\.gemini\config on Windows; $HOME/.gemini/config on macOS/Linux) and read <GEMINI_CONFIG>/plugins/continuous-learning/skills/continuous-learning/references/learning_index.md.
2. Check whether <WORKSPACE_ROOT> contains an AGENTS.md, GEMINI.md, or .agents/ directory.
3. Summarize the project's stack, entrypoints, test runner, and which global skills from learning_index.md apply—without loading unrelated skills or making edits.
```
