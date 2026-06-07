# NX CAD Translation Notes

## Local NX Installation

- NX root: `E:\software\NX2506`
- NX binary folder: `E:\software\NX2506\NXBIN`
- STEP importer: `step214ug.exe`
- AP242 STEP importer: `step242.exe`
- Journal runner: `run_journal.exe`
- Default JT config observed in NX UI: `E:\software\NX2506\pvtrans\tessUG.config`

## STEP Import

`step214ug.exe` usage observed locally:

```text
step214ug.exe <input file> o=<output file> d=<def file> l=<log file>
```

The input file is required. The settings file is optional; NX uses default settings when it is not supplied.

`step242.exe` usage observed locally:

```text
step242.exe <input file> o=<output file> d=<def file> l=<log file> -outDir=<output directory>
```

Use schema detection before selecting an importer:

- `AP242`: use `step242.exe`.
- `AP214`: use `step214ug.exe`.
- `AP203`: use `step203ug.exe`.

## JT Export

NXOpen exposes `JtCreator` through `Session.PvtransManager.CreateJtCreator()`.

Useful options:

- `JtfileStructure = FileStructurePerPart`: Preserve an assembly-like JT structure.
- `JtfileStructure = FileStructureMonolithic`: Write a single monolithic JT.
- `JtWrite = FileWriteAll`: Write assembly and part data.
- `OutputJtFile`: Target JT path.
- `ConfigFile`: NX JT tessellation config.

For Process Simulate, prefer per-part structure first. Use monolithic only for simple viewing or when a single file is required.

## Known Limits

- This workflow cannot repair a bad STEP source file.
- If the source STEP has broken assembly transforms, NX may import visible geometry but place components incorrectly.
- JT export should be treated as packaging and lightweighting; it does not fix source assembly semantics.
