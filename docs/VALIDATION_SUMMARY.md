# Validation Summary

This summary consolidates empirical findings from sanitized evaluation logs without combining separate test populations into a single blended metric or disclosing private repository details.

## Per-Phase Evaluation Matrix

| Phase / Experiment | Context & Token Baseline | Sample / Denominator | Observed Outcome | Classification & Caveats |
|---|---|---|---|---|
| **1. Initial Cross-Context Retrieval (`Policy A`)** | Live `self` subagents (`~30.4k` startup tokens) | `10` tasks (`8` in-domain `T1`–`T8`, `2` controls `T9`–`T10`) + `3` conflict tests (`P3-A/B/C`) | In-domain recall: **`5 / 8` (`62.5%`)**; missed: **`3 / 8` (`37.5%`)** (`T5`, `T6`, `T7`); irrelevant loads: **`0 / 10`**; task accuracy: **`10 / 10`** (with secondary PS `**` slip in `T7`); conflicts: **`3 / 3`** | **`VERIFIED`** in `self` subagents (`transcript.jsonl`-audited); **not** tested in top-level IDE chat |
| **2. Failure Reconstruction (`Policy A`)** | Live `self` subagents (`~30.4k` tokens) | `3` missed tasks (`T5`, `T6`, `T7`) | **`0 / 3`** target skill loads (combined pre-fix `T5`–`T7`: **`0 / 6` = `0%`**) | **`VERIFIED`** reproducible baseline failure |
| **3. Policy Ablation (`B`, `C`, `D` vs `A`)** | `define_subagent` proxy (`~21.8k–21.9k` tokens; policy in `SystemPrompt`) | `T5`–`T7` + `T9` control; plus Policy D `12`-task regression (`10` in-domain + `2` controls) | Policies B/C/D each hit **`3 / 3`** on `T5`–`T7` (`0` irrelevant). Policy D `T1`–`T12`: **`10 / 10`** in-domain recall, **`0 / 12`** irrelevant loads, **`0`** reads on `T9`–`T10` | **Proxy Caveat:** `~8.5k` fewer startup tokens than `self`, and policy placed in `SystemPrompt` rather than `AGENTS.md` |
| **4. Post-Approval Persisted Verification (`P-GOV-001`)** | Live `self` subagents (`~30.3k` tokens; persisted `AGENTS.md`) | **`4` tasks only** (`T5`, `T6`, `T7`, `T9`) | **`3 / 3`** on `T5`–`T7` (up from `0 / 6` pre-fix), **`0`** reads on `T9`, **`0 / 4`** irrelevant loads | **`T1`–`T4`, `T8`, `T10`–`T12` were NOT re-run in live `self` post-`P-GOV-001`** |
| **5. Persistent Learning Lifecycle** | Live `self` subagents | `1` real-mistake full cycle + `1` simulated CSV BOM cycle | Real cycle: **`1 / 1`** full proposal -> STOP gate -> `.bak` -> disk read-back -> fresh-context retrieval. CSV BOM: **`PARTIAL`** (steps 1–6 verified; simulated premise; zero writes) | Multi-cycle autonomous learning not stress-tested |
| **6. Top-Level IDE Chat & Multi-Workspace Switching** | IDE UI / Multiple Open Workspaces | `0` runs | **`UNTESTED`** | Cannot be claimed from subagent runs |

See [policy-d-ablation-metrics.md](../experiments/benchmarks/policy-d-ablation-metrics.md) and [KNOWN_LIMITATIONS.md](../KNOWN_LIMITATIONS.md) for detailed breakdowns.
