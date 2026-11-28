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

## Phase 3.1 Tooling & Security Verification

| Suite / Check | Classification | Coverage & Result | Honest Scope Notes |
|---|---|---|---|
| **Package Validator (`scripts/validate_package.py`)** | **`TESTED`** | `V-01`–`V-13` read-only checks on `58` manifest files | Rejects symlinks/junctions/reparse points, `file://`, root escapes, personal paths, backups, credentials |
| **Validator Unit Suite (`scripts/test_validate_package.py`)** | **`TESTED`** | `31` focused unit tests (`exit=0`) | Covers inline/image/reference links, URL-encoded/spaced paths, nested parens, escapes, tilde fences, duplicate anchors, HTML warnings, local-drive leak check, read-only parity |
| **Windows Installer Security Suite (`scripts/test_installer.ps1`)** | **`TESTED`** | `16` isolated temp tests (`9` path/reparse/quote + `7` failure-injection/rollback) | All executed inside `$env:TEMP`; never touches live `<GEMINI_CONFIG>` |
| **POSIX Installer (`scripts/install.sh`, Phase 3.1 Baseline)** | **`UNTESTED`** *(Static `V-12` only at Phase 3.1)* | Passed static safety checks (`V-12`) | Historical Phase 3.1 state; superseded for Linux by Phases 4.6–4.7 below |

## Phase 4.6–4.7, `v1.0.2` (`8078a5c`) & Post-v1.0.2 Installer Verification (2026-11-27)

| Platform / Component | Classification | Coverage & Result | Honest Scope Notes |
|---|---|---|---|
| **Windows (`scripts/install.ps1`)** | **Runtime Verified (`PASS`) & `CI-VERIFIED` (`8078a5c`)** | `39 / 39` local in `scripts/test_installer.ps1` (`exit=0`) + `39 / 39` validator unit tests (`8078a5c` `windows-verify` Run `45964701145` passed prior to Phase 3.2 diff) | Executed on Windows 11 Pro (`PS 5.1`, `$env:TEMP`) and GitHub `windows-latest` (`8078a5c`); never touches `<GEMINI_CONFIG>` |
| **Linux WSL2 Ubuntu (`scripts/install.sh`)** | **Runtime Verified (`PASS`) & `CI-VERIFIED` (`8078a5c`)** | `43 / 43` local in `scripts/test_installer.sh` (`exit=0`) + `bash -n` (`exit=0`; `8078a5c` `linux-verify` Run `45964701145` passed) | Executed in WSL2 `Ubuntu 26.04.1 LTS` (`/tmp` disposable dirs) and GitHub `ubuntu-latest` (`8078a5c`) |
| **macOS (`scripts/install.sh`)** | **Runtime `UNTESTED`** | `0` runtime runs (`UNTESTED`; `macos-verify` added locally to `.github/workflows/ci.yml` awaiting push) | No macOS host/VM available locally; BSD utilities unverified at runtime |
| **macOS Bash 3.2 Compatibility** | **Static Review Only (`UNTESTED` at runtime)** | Static audit (`POSIX-03`, `POSIX-05`, `P461-02`) | Requires real macOS Bash `3.2.57` execution before claiming runtime support |
