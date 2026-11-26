# How the Continuous Learning Loop Works

The `continuous-learning` plugin turns verified debugging discoveries and user corrections into persistent rules or skills **only after explicit human approval**.

## Five-Phase Lifecycle

1. **Detect Learning Opportunities:** Triggered when a user corrects an approach, a root-cause bug recurs across sessions, or a reusable engineering invariant is verified (not on routine edits).
2. **Analyze Root Cause & Existing Coverage:** Determine what failed, the false assumption, the empirical root cause, the verified fix, the correct layer (Layer 1 global rule, Layer 2 skill, or Layer 3 workspace `AGENTS.md`), and whether `learning_index.md` already covers it.
3. **Draft `learning_proposal.md` and STOP:** Present Mistake Analysis, Proposal IDs, target types, exact destination paths, complete content/diffs, expected benefits, and risk assessment using [learning_proposal.template.md](../templates/learning_proposal.template.md), then **STOP** without modifying any config file.
4. **Apply Approved Proposals Only & Verify:**
   - Create a timestamped backup (`<file>.bak.<YYYYMMDD_HHMMSS>`) before modifying any existing file.
   - Apply only explicitly approved proposals, preserving unrelated rules.
   - Update `learning_index.md` and append to the 8-column `learning_history.md`.
   - Read back every edited file from disk to verify integrity and zero duplicate/contradictory rules.
5. **Cross-Project Startup Review:** At the start of a new project or specialized task, read `learning_index.md` and load only matching domain skills—never leaking project-specific paths or schemas across repositories.
