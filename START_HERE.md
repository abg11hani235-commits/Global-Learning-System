# Start Here

Follow this 5-minute path to understand, verify, and adopt the Global Learning System safely.

## 1. Understand the System
1. Read [ARCHITECTURE.md](./docs/ARCHITECTURE.md) to see how **Always-On Rules**, **Selective Index**, **On-Demand Skills**, and **Workspace `AGENTS.md`** work together.
2. Browse [SKILLS_CATALOG.md](./SKILLS_CATALOG.md) and [LEARNING_CATALOG.md](./LEARNING_CATALOG.md).

## 2. Validate the Package Before Installing
Run the strictly read-only validator from the repository root:

```powershell
python .\scripts\validate_package.py
```

Or on macOS/Linux:

```bash
python3 ./scripts/validate_package.py
```

## 3. Preview Installation Safely (`-DryRun` / `--dry-run`)
On Windows (PowerShell 5.1+):

```powershell
.\scripts\install.ps1 -DryRun -Mode plugin
```

Read [INSTALLATION.md](./docs/INSTALLATION.md) for **Plugin Mode** vs. **Skills-Only Mode**, `<GEMINI_CONFIG>` resolution, and how your existing personal `learning_index.md`, `learning_history.md`, and `project_profiles.md` files are protected.

## 4. Explore Templates, Prompts, & Examples
- Use [learning_proposal.template.md](./templates/learning_proposal.template.md) when capturing new verified lessons.
- Review [examples/README.md](./examples/README.md) and [PROMPTS_CATALOG.md](./PROMPTS_CATALOG.md) for worked examples and reusable prompts.
- Check [KNOWN_LIMITATIONS.md](./KNOWN_LIMITATIONS.md) before relying on untested platform behaviors.
