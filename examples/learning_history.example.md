# Continuous Learning Approval History (`[SYNTHETIC EXAMPLE]`)

> **Notice:** **`[SYNTHETIC EXAMPLE]`** — Demonstrates the 8-column history schema with fictional entries only. Personal records are excluded.

| Lesson ID | Date | Category | Problem | Root cause | Verified solution | Related Skill | Approval status |
|---|---|---|---|---|---|---|---|
| `[SYNTHETIC EXAMPLE]` `SYN-001` | 2026-01-15 | Windows Data Export | Arabic/Unicode CSV files exported from Python turned into mojibake in Excel on Windows | Plain `utf-8` omits the UTF-8 BOM expected by Windows Excel legacy codepage detection | Export spreadsheet-facing CSVs with `encoding="utf-8-sig"` and document BOM trade-offs | `windows-python-powershell-env` | Synthetic Example (Not Applied) |
| `[SYNTHETIC EXAMPLE]` `SYN-002` | 2026-01-20 | Test Verification | Integration test suite printed passing assertions while exiting `-1073741819` on teardown | Verification check inspected stdout count instead of `$LASTEXITCODE` | Always check and report `$LASTEXITCODE` alongside printed assertion counts | `windows-python-powershell-env` | Synthetic Example (Not Applied) |
