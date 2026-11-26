---
name: nlp-span-coreference-qa
description: >-
  Checklist and verification workflow for span-based NLP and cross-document
  coreference pipelines (Parquet span indexing, fallback coordinate provenance,
  topic/cluster scoping, leak-free validation tuning, hierarchy checks, and
  notebook execution). Use when building or reviewing span extraction,
  text normalization, coreference clustering, or Jupyter pipeline verification.
---

# NLP Span Extraction & Coreference QA Workflow

## 1. Verify Span Indexing Before Extracting
1. Never assume `[start, end)` vs `[start, end]`. Inspect real annotated rows first:
   - Check whether `start == end` spans occur (proves 0-based **inclusive** end: `tokens[start : end + 1]`).
   - Check whether `end == len(tokens)` occurs (proves **exclusive** end: `tokens[start : end]`).
2. Cross-check flattened spans (`flatten_mentions`) against document-level spans (`mentions` + `tokens[snippet_idx]`) across every split.

## 2. Preserve Provenance on Fallback
When `flatten_mentions` is out-of-bounds or disagrees with document-level `mentions`:
- Preserve raw flattened coordinates (`flat_start`, `flat_end`) and document coordinates (`doc_start`, `doc_end`, `snippet_index`) in separate fields — **never** overwrite flattened coordinates with document coordinates.
- Record an explicit `coordinate_source` (`"flatten_tokens"` vs `"doc_tokens_fallback"`).
- Check cluster ID consistency (`raw_cluster_id == doc_cluster_id`), log mismatches with `logger.warning`, and never silently mutate gold cluster IDs.

## 3. Bracket-Aware Scientific Normalization
- Strip outer wrapper brackets like `(BERT)` -> `bert` only when symmetric.
- Never strip a trailing `)`, `]`, or `}` if a matching opening bracket exists inside the mention (e.g., preserve `rectified linear units ( relu )`) and keep technical suffixes (`C++`, `C#`).

## 4. Scope Clusters, Separate Hierarchy, and Enforce Config Parity
- Namespace local cluster IDs (`{split}::t{topic_id}::c{raw_id}`) and confine clustering & evaluation within topic boundaries.
- Validate hierarchical `relations` per split (cycles, multi-parent nodes, missing clusters, duplicate edges, self-relations, connectivity) separately from flat pairwise evaluation.
- Ensure every key in `config.yaml` (e.g., `clustering.algorithm`) actively controls execution (`"auto"` + `candidate_algorithms` or pinned value) and freeze validation choices before touching test data.

## 5. Notebook Execution (`nbconvert`)
- Include `os.chdir(ROOT)` in notebook setup cells so `nbconvert --execute` inside `notebooks/` resolves repo-relative paths (`data/`, `config.yaml`, `outputs/`) consistently.
