# Learning Proposal: Windows Spreadsheet UTF-8 BOM CSV Export (`[SYNTHETIC EXAMPLE]`)

> **Notice:** **`[SYNTHETIC EXAMPLE]`** — Demonstrates how to draft `learning_proposal.md` and stop at the approval gate before touching any config file.

---

## A. Mistake & Gap Analysis

- **Observed Incident:** Opening a Python-exported UTF-8 CSV containing non-ASCII text in Microsoft Excel on Windows displayed mojibake.
- **Incorrect Assumption:** Assumed `encoding="utf-8"` works uniformly for both CLI tools and Windows Excel.
- **Verified Root Cause:** Plain `utf-8` omits the UTF-8 BOM (`EF BB BF`), causing Windows Excel to fall back to a legacy single-byte codepage.
- **Verified Fix:** Use `encoding="utf-8-sig"` for spreadsheet-facing CSV exports on Windows (while keeping plain `utf-8` or BOM-aware reading for strict UNIX CLI pipelines).
- **Scope & Coverage Check:** Global skill update (`windows-python-powershell-env` / `L-004`) + `learning_index.md` summary sync; verified absent from current `SKILL.md`.

---

## B. Proposed Changes

### Proposal `EX-001` — Document Spreadsheet CSV BOM Handling in `L-004`
- **Target Type:** Global Skill
- **Exact Destination Path:** `<GEMINI_CONFIG>/skills/windows-python-powershell-env/SKILL.md`
- **Proposed Addition:**
  > Export Windows Excel-facing CSVs containing non-ASCII characters with `encoding="utf-8-sig"`, and read potentially BOM-prefixed CSVs with `utf-8-sig` so `\ufeff` does not corrupt header keys.

### Proposal `EX-002` — Record Lesson in 8-Column `learning_history.md`
- **Target Type:** Global Reference
- **Exact Destination Path:** `<GEMINI_CONFIG>/plugins/continuous-learning/skills/continuous-learning/references/learning_history.md`
- **Proposed Row:** `SYN-001` (see [learning_history.example.md](./learning_history.example.md)).

---

## C. Expected Benefits & D. Risk Assessment
- **Benefits:** Prevents recurring Excel encoding bugs and `KeyError: '\ufeffid'` header mismatches.
- **Risks:** Low; strict UNIX parsers expecting no BOM must be kept on `utf-8`. Create `.bak.<timestamp>` before editing.

## Approval Gate (STOP)
1. Which proposals do you approve?
2. Which proposals do you reject?
3. Do you want to edit any proposal before implementation?
