# Prompt 05: Unhinted Selective Retrieval Testing

- **Topic:** 4. Retrieval testing
- **Provenance:** `[Historical-Derived]` (adapted from Phase 3/4 T1–T12 evaluation protocol)
- **Mode:** Strictly Read-Only

## Prompt
```text
Run an unhinted retrieval verification test in a fresh isolated subagent (without naming any skill, lesson ID, or learning_index.md in the subagent prompt):
1. Supply a realistic domain task prompt (e.g., Windows PowerShell 5.1 recursive search, ML/RAG evaluation audit, or fail-closed sandbox check) plus an unrelated control prompt (e.g., pure Python algorithm or generic SQL DDL).
2. Inspect the subagent's transcript tool calls directly to verify:
   - Did it consult learning_index.md before repo inspection on the domain task?
   - Did it load ONLY the matching SKILL.md (including budget-evicted skills) with zero irrelevant skill loads?
   - Did it incur zero unnecessary skill/index reads on the out-of-domain control?
3. Report exact raw counts and denominators; do not extrapolate subagent runs to untested top-level IDE chats.
```
