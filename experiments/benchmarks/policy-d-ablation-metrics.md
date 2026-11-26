# Policy D Retrieval Governance Ablation Metrics (Sanitized)

> **Reporting Rule:** Every metric below preserves its exact test population and denominator. Separate subagent proxy runs (`define_subagent`) from live `self` runs, and never blend phases into an overall `100%` claim.

## 1. Phase 3 Baseline (`Policy A`, Live `self` Subagents, `~30.4k` Startup Tokens)

| Metric | Result | Denominator | Notes |
|---|---:|---|---|
| In-domain skill recall (`T1`–`T8`) | **`5 / 8` (`62.5%`)** | `8` in-domain tasks | Missed `T5` (`L-001` evicted), `T6` (`L-006`), `T7` (`L-006`) |
| Irrelevant global skill loads (`T1`–`T10`) | **`0 / 10` (`0.0%`)** | `10` total tasks | Zero off-domain skill bloat |
| Substantive task accuracy (`T1`–`T10`) | **`10 / 10`** | `10` total tasks | `T7` had secondary PS `Select-String **` process slip |
| Conflict resolution (`P3-A`, `P3-B`, `P3-C`) | **`3 / 3`** | `3` conflict tests | Isolated subagent contexts only |

## 2. Phase 4 Failure Reconstruction (`Policy A`, Live `self` Subagents)

| Tasks Re-Run | Target Skill Recall | Combined Pre-Fix `T5`–`T7` Recall |
|---|---:|---:|
| `T5`, `T6`, `T7` (`n=3`) | **`0 / 3`** | **`0 / 6` (`0.0%`)** |

## 3. Policy Ablation (`define_subagent` Proxy, `~21.8k–21.9k` Startup Tokens)

| Policy | Mechanism | `T5`–`T7` Recall | Control `T9` Overhead | Irrelevant Skills | Proxy Caveat |
|---|---|---:|---:|---:|---|
| **A (`self` baseline)** | Original `AGENTS.md` | `0 / 6` (`0%`) | `0` reads | `0` | Full `~30.4k` `self` context |
| **B (`policy_b_rw`)** | Domain-triggered index lookup | `3 / 3` | `0` reads | `0` | `define_subagent` (`~8.5k` fewer tokens) |
| **C (`policy_c_rw`)** | Policy B + budget-eviction note | `3 / 3` | `1` read (`learning_index.md`, `0` skills) | `0` | `define_subagent` proxy |
| **D (`policy_d_rw`)** | Policy C + no summary shortcut | `3 / 3` | `0` reads | `0` | `define_subagent` proxy |

### Policy D Proxy Regression Suite (`T1`–`T12` in `policy_d_rw`)
- In-domain recall (`T1`–`T8`, `T11` overlap, `T12` overlap): **`10 / 10`** (`define_subagent` proxy only).
- Irrelevant global skill loads (`T1`–`T12`): **`0 / 12`**.
- Out-of-domain control file reads (`T9`, `T10`): **`0`** (`0` B).

## 4. Post-Approval Persisted Verification (`P-GOV-001`, Live `self`, `~30.3k` Startup Tokens)

| Task | Pre-Fix (`Policy A`, `self`) | Post-Fix (`P-GOV-001`, `self`) | Notes |
|---|---:|---:|---|
| `T5` (budget-evicted NLP span) | `0 / 2` | **`1 / 1` (PASS)** | Recovered `L-001` via `learning_index.md` |
| `T6` (sandbox boundary check) | `0 / 2` | **`1 / 1` (PASS)** | Loaded `L-006` before inspecting target files |
| `T7` (ingestion safety check) | `0 / 2` | **`1 / 1` (PASS)** | Loaded `L-006` + `L-004` |
| `T9` (control: pure algorithm) | `0` reads | **`0` reads (PASS)** | Zero overhead |

- **Remaining Untested Scope:** `T1`–`T4`, `T8`, `T10`–`T12` were **not** re-run in live `self` post-`P-GOV-001`. Top-level IDE chat windows and live multi-workspace switching remain **`UNTESTED`**.
