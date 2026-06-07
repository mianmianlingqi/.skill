---
name: office-workflow
description: High-quality Office deliverable workflow for creating, editing, and verifying PowerPoint presentations, Excel spreadsheets, and Word documents. Use when Codex needs to make PPTX slides, XLSX workbooks, DOCX reports, Office-ready files, or office-style artifacts with robust layout, formulas, formatting, export, and visual/structural verification.
---

# Office Workflow

Use this skill to produce polished Office deliverables. Default to file-level generation and verification, not desktop UI clicking.

## Tool Preference

1. Use the built-in `Presentations`, `Spreadsheets`, and `Documents` skills/plugins when available.
2. Use file-level MCPs as optional helpers:
   - `python-office-mcp-server` for broad DOCX/XLSX/PPTX file operations.
   - `docx-mcp` for formal DOCX editing, comments, tracked changes, and structure review.
   - `excel-mcp-server` for focused XLSX formulas, sheets, and workbook operations.
3. Use real Office COM/desktop MCPs only when explicitly needed for high-fidelity PowerPoint/Excel/Word behavior, export, or compatibility checks.
4. Avoid mouse-click and coordinate-based UI automation unless the user explicitly asks for desktop control.

## Shared Workflow

For every Office task:

1. Identify deliverable type, audience, purpose, source materials, constraints, language, and final file format.
2. Use existing templates, brand assets, examples, or repo/project conventions before inventing a new style.
3. Create or edit the file in a workspace path the user can access.
4. Verify the artifact before final delivery.
5. Report the output path, verification performed, and any residual risks.

When the user gives incomplete requirements, make conservative choices and proceed unless the missing information would materially change the artifact.

## PowerPoint Quality Bar

For PPTX tasks:

- Build the actual presentation, not a text outline.
- Prefer clear slide hierarchy, restrained density, consistent spacing, and visual rhythm.
- Include relevant visuals, charts, tables, or diagrams when they improve communication.
- Avoid text overflow, tiny body text, crowded pages, inconsistent alignment, and decorative clutter.
- Render or screenshot slides after generation whenever the available toolchain supports it.
- Inspect every slide for clipped text, missing images, low contrast, layout drift, and unreadable charts.
- Iterate until the deck is presentable, then deliver the PPTX path.

Minimum checks:

- Page count matches the requested scope.
- Titles, section flow, and final summary are coherent.
- Slide text fits its boxes.
- Charts/tables have labels and units where needed.
- Exported/rendered pages are visually non-broken.

## Spreadsheet Quality Bar

For XLSX/CSV tasks:

- Confirm or infer data source, fields, calculation goal, and output sheets.
- Keep raw data, calculation areas, and summary views clearly separated when the workbook is non-trivial.
- Use formulas where the workbook should remain recalculable.
- Use stable ranges and clear headers; avoid hidden magic numbers.
- Apply readable number formats, alignment, freeze panes, filters, and chart labels when helpful.
- Verify formulas, referenced ranges, chart ranges, and key totals.

Minimum checks:

- Key totals or aggregates match expected values.
- Formula ranges cover all intended rows.
- Charts point to the correct data range.
- Workbook opens and contains the expected sheets.

## Document Quality Bar

For DOCX tasks:

- Confirm or infer document type, audience, tone, structure, length, and citation requirements.
- Use clear heading hierarchy and consistent paragraph styles.
- Preserve or create professional formatting for tables, figures, captions, page breaks, and headers/footers.
- For formal documents, prefer visual verification by rendering pages or exporting PDF when available.
- For review tasks, prioritize substantive issues, structure, consistency, and formatting risks over cosmetic trivia.

Minimum checks:

- Heading hierarchy is coherent.
- Tables and images fit the page.
- Required sections are present.
- References/citations are not invented.
- Export/render output is visually acceptable when available.

## MCP Installation Guidance

Do not install every Office MCP by default. Install in this order when the user asks to add MCP support:

1. `python-office-mcp-server` for broad file-level Office automation.
2. `docx-mcp` for advanced Word workflows.
3. `excel-mcp-server` for dedicated Excel workflows.
4. PowerPoint COM MCPs only for high-fidelity desktop PowerPoint requirements.

After installing or configuring an MCP, validate it only with test files first. Do not operate on production files until a small create/read/edit roundtrip succeeds.

## Delivery Notes

In the final response, include:

- What was created or changed.
- The absolute output path.
- What verification was performed.
- Any limitations or unverified risks.
- Practical next steps when useful.
