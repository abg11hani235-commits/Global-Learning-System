# Prompt 04: Approval-Gated Update & 8-Column History Sync

- **Topic:** 3. Approval-gated updates
- **Provenance:** `[Historical-Derived]` (adapted from P-LF-001 / P-GOV-001 apply workflow, updated for 8-column history)
- **Mode:** Post-Approval Execution Only

## Prompt
```text
Apply ONLY the Proposal IDs I explicitly approved above (leave all other proposals and unrelated rules untouched):
1. Create a timestamped backup (<file>.bak.<YYYYMMDD_HHMMSS>) before modifying any existing file.
2. Apply the approved changes to the exact target paths only.
3. Update learning_index.md (if approved) and append a row to learning_history.md using the 8-column schema:
   | Lesson ID | Date | Category | Problem | Root cause | Verified solution | Related Skill | Approval status |
   (Escape any literal `|` inside table cells.)
4. Read back every modified file from disk to verify contents, byte limits (<24,000 B for AGENTS.md), and table column parity, and report the exact backup paths and SHA-256 hashes.
```
