---
name: ml-nlp-eval-integrity
description: >-
  Experimental integrity checklist for ML, NLP, RAG, and model-serving code.
  Use when evaluating or comparing models, tuning thresholds, building RAG
  context assemblers, handling char-offset spans, or serving evictable models
  under concurrency.
---

# ML, NLP & RAG Evaluation Integrity Workflow

## 1. Split Isolation & Exposure Honesty
1. Freeze all model selection, hyperparameters, linkage choices, and thresholds strictly on the validation split before running final test evaluation.
2. If any earlier exploratory experiment inspected test metrics, never describe the test split as "untouched", "pristine", or "independently unseen"; disclose the prior exposure explicitly.

## 2. Shortcut, Ablation, & Threshold Audits
1. Run input/shortcut ablations (e.g., answer-only, length-only, missing-evidence) to verify models rely on evidence grounding rather than dataset length or formatting artifacts.
2. When comparing models, state explicitly whether task heads are trained or randomly initialized (`0%` scores on untrained heads must be labeled as untrained baselines).
3. In multi-class thresholded classification (e.g., NLI entailment/neutral/contradiction), enforce class dominance (`p_target >= p_competing`) so neutral-dominant predictions are not misclassified.
4. When tuning thresholds on balanced validation sets, inspect `Balanced Accuracy` / `Macro F1` alongside positive-class `F1` to prevent all-positive threshold collapse.
5. Label raw softmax scores as uncalibrated relative scores unless probability calibration is empirically verified.

## 3. Retrieval Benchmarks & Context Expansion
1. **Depth Parity:** Ensure every compared retriever/reranker outputs at least `max(eval_ks)` candidates (e.g., `top_k >= 10` for `Recall@10`) so metrics are not silently truncated.
2. **Index Integrity:** Verify vector collection count, embedding dimension, and ID bijection against the frozen corpus before running benchmarks.
3. **Small-to-Big Expansion:** Emit retrieved seeds in exact reranker order ahead of subordinate adjacent context chunks; never sort `[c_{i-1}, c_i, c_{i+1}]` by chunk index if it demotes the Rank-1 seed. Deduplicate via `seen_cids` and enforce document/page boundaries.
4. **Latency & Benchmark Honesty:** Separate cold-start end-to-end latency from warm/cached or single-stage timings, measure GPU memory via `torch.cuda.memory_allocated()`, and never present deterministic unit/regex fixture suites as live LLM accuracy.

## 4. Span Offsets & Model-Serving Concurrency
1. **Character Offsets:** Never call `.strip()` on input text before character-offset tokenization; trim outer whitespace by adjusting `[start_char, end_char)` afterward so `raw_context[start_char:end_char] == answer`.
2. **Thread-Safe Model Lifecycles:** Protect the entire inference lifecycle (preprocessing/tokenization -> forward -> decode) under a reentrant lease/lock (`RLock`). Wrapper proxies must never expose `.model`, `.tokenizer`, bound methods, `_last_instance`, or `_manager` outside an active lease.
