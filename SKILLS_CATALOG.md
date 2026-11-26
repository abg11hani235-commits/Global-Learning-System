# Skills Catalog

This package ships **exactly 5 `SKILL.md` skills** (`1` plugin-bundled governance skill + `4` standalone domain skills).

| ID | Skill Name | Package Path | Scope | Size | Primary Trigger / Purpose |
|---|---|---|---|---:|---|
| `L-002` | `continuous-learning` | [SKILL.md](./plugins/continuous-learning/skills/continuous-learning/SKILL.md) | Global Governance | `~2.5 KB` | Approval-gated 5-phase learning workflow: detect mistake, analyze root cause, draft `learning_proposal.md` + STOP, back up & apply approved changes, cross-project review. |
| `L-001` | `nlp-span-coreference-qa` | [SKILL.md](./skills/nlp-span-coreference-qa/SKILL.md) | NLP / Coreference (Optional Domain) | `~2.7 KB` | Verify `[start, end]` vs `[start, end)` span indexing, preserve fallback provenance, bracket-aware normalization, topic/cluster scoping, hierarchy checks, `nbconvert` CWD. |
| `L-004` | `windows-python-powershell-env` | [SKILL.md](./skills/windows-python-powershell-env/SKILL.md) | Windows / Python / PS 5.1 | `~2.8 KB` | Verify real Python `sys.executable`, avoid MS Store stubs, PowerShell 5.1 `;` chaining, quote-safe Python invocation, `Get-ChildItem` over `Select-String **`, Docker/Git pre-flight, `0xC0000005` exit codes. |
| `L-005` | `ml-nlp-eval-integrity` | [SKILL.md](./skills/ml-nlp-eval-integrity/SKILL.md) | ML / NLP / RAG / Concurrency | `~3.1 KB` | Split isolation & exposure honesty, shortcut ablations, untrained-head & softmax calibration disclosure, NLI class dominance, RAG `top_k` parity, seed-first context expansion, char-offset `.strip()` safety, `RLock` proxy leases. |
| `L-006` | `production-audit-and-security-boundaries` | [SKILL.md](./skills/production-audit-and-security-boundaries/SKILL.md) | Security / Ingestion / Wiring | `~2.7 KB` | Fail-closed container/sandbox isolation, no `docker.sock`, uniform auth/upload/locale-PII parity, backup-first key-merged ingestion, live UI-to-API tracing, repo/doc hygiene. |
