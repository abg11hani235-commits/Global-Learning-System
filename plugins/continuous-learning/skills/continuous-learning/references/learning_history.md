# Continuous Learning Approval History

> **Schema Note (8-Column Format):** This table uses the 8-column schema (`Lesson ID`, `Date`, `Category`, `Problem`, `Root cause`, `Verified solution`, `Related Skill`, `Approval status`). It is **not backward-compatible** with legacy 5-column tables without manual migration. Personal records are intentionally excluded from this distributable reference; replace or append only your own approved entries locally, and escape literal `|` characters inside cells.

| Lesson ID | Date | Category | Problem | Root cause | Verified solution | Related Skill | Approval status |
|---|---|---|---|---|---|---|---|
| `[SYNTHETIC EXAMPLE]` `SYN-001` | 2026-01-15 | Windows Data Export | Arabic/Unicode CSV files exported from Python turned into mojibake in Excel on Windows | Plain `utf-8` omits the UTF-8 BOM expected by Windows Excel legacy codepage detection | Export spreadsheet-facing CSVs with `encoding="utf-8-sig"` and document BOM trade-offs for CLI parsers | `windows-python-powershell-env` | Synthetic Example (Not Applied) |
