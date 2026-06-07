[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath,

    [string]$NxRoot = "E:\software\NX2506",

    [string]$WorkDir = "A:\project\nx_work",

    [ValidateSet("auto", "step242", "step214", "step203")]
    [string]$StepImporter = "auto",

    [ValidateSet("perpart", "monolithic", "mimic", "fullshatter")]
    [string]$Structure = "perpart",

    [string]$JtConfig = "",

    [switch]$KeepPrt,

    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message"
}

function Write-Fail {
    param([string]$Message)
    Write-Host "[ERROR] $Message" -ForegroundColor Red
}

try {
    $inputItem = Get-Item -LiteralPath $InputPath
    $nxBin = Join-Path $NxRoot "NXBIN"
    $stepExeName = "step214ug.exe"
    $stepExe = Join-Path $nxBin $stepExeName
    $runJournal = Join-Path $nxBin "run_journal.exe"
    $journal = Join-Path $PSScriptRoot "ExportJt.vb"

    if (-not (Test-Path -LiteralPath $runJournal)) {
        throw "NX journal runner not found: $runJournal"
    }
    if (-not (Test-Path -LiteralPath $journal)) {
        throw "JT export journal not found: $journal"
    }

    if ([string]::IsNullOrWhiteSpace($JtConfig)) {
        $JtConfig = Join-Path $NxRoot "pvtrans\tessUG.config"
    }

    $resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
    $outputDir = Split-Path -Parent $resolvedOutput
    if ($outputDir -and -not (Test-Path -LiteralPath $outputDir)) {
        New-Item -ItemType Directory -Path $outputDir | Out-Null
    }

    if (-not (Test-Path -LiteralPath $WorkDir)) {
        New-Item -ItemType Directory -Path $WorkDir | Out-Null
    }

    $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $jobDir = Join-Path $WorkDir "nx_convert_$stamp"
    New-Item -ItemType Directory -Path $jobDir | Out-Null

    $ext = $inputItem.Extension.ToLowerInvariant()
    $stagePrt = Join-Path $jobDir "input.prt"
    $stepLog = Join-Path $jobDir "step-import.log"
    $stepConsoleLog = Join-Path $jobDir "step-import-console.log"
    $jtLog = Join-Path $jobDir "jt-export.log"

    Write-Info "Input: $($inputItem.FullName)"
    Write-Info "Output JT: $resolvedOutput"
    Write-Info "Work dir: $jobDir"

    if ($ext -eq ".prt") {
        Copy-Item -LiteralPath $inputItem.FullName -Destination $stagePrt -Force
        Write-Info "Input is PRT; STEP import skipped."
    }
    elseif ($ext -eq ".step" -or $ext -eq ".stp") {
        $stageStep = Join-Path $jobDir ("input" + $ext)
        Copy-Item -LiteralPath $inputItem.FullName -Destination $stageStep -Force

        $selectedImporter = $StepImporter
        if ($StepImporter -eq "auto") {
            $schemaProbe = Get-Content -LiteralPath $stageStep -TotalCount 120 -ErrorAction SilentlyContinue
            $schemaText = ($schemaProbe -join "`n").ToUpperInvariant()
            if ($schemaText -match "AP242") {
                $selectedImporter = "step242"
            }
            elseif ($schemaText -match "AP203") {
                $selectedImporter = "step203"
            }
            else {
                $selectedImporter = "step214"
            }
        }

        switch ($selectedImporter) {
            "step242" { $stepExeName = "step242.exe" }
            "step203" { $stepExeName = "step203ug.exe" }
            default { $stepExeName = "step214ug.exe" }
        }

        $stepExe = Join-Path $nxBin $stepExeName
        if (-not (Test-Path -LiteralPath $stepExe)) {
            throw "STEP importer not found: $stepExe"
        }

        $stepArgs = @($stageStep, "o=$stagePrt", "l=$stepLog")
        if ($selectedImporter -eq "step242") {
            $stepArgs += "-outDir=$jobDir"
        }

        Write-Info "Running $stepExeName for STEP import."
        if ($DryRun) {
            Write-Info "DryRun: $stepExe $($stepArgs -join ' ')"
        }
        else {
            & $stepExe @stepArgs 2>&1 | Tee-Object -FilePath $stepConsoleLog
            if ($LASTEXITCODE -ne 0) {
                throw "STEP import failed, exit code $LASTEXITCODE, log: $stepLog, console: $stepConsoleLog"
            }
            if (-not (Test-Path -LiteralPath $stagePrt)) {
                throw "STEP import did not create PRT: $stagePrt"
            }
        }
    }
    else {
        throw "Unsupported input extension: $ext"
    }

    $jtArgs = @("-nx", $journal, "-args", $stagePrt, $resolvedOutput, $JtConfig, $Structure)
    Write-Info "Running NX Open journal for JT export."
    if ($DryRun) {
        Write-Info "DryRun: $runJournal $($jtArgs -join ' ')"
        return
    }

    & $runJournal @jtArgs *> $jtLog
    if ($LASTEXITCODE -ne 0) {
        throw "JT export failed, exit code $LASTEXITCODE, log: $jtLog"
    }
    if (-not (Test-Path -LiteralPath $resolvedOutput)) {
        throw "JT export finished but output file was not found: $resolvedOutput"
    }

    if (-not $KeepPrt) {
        Remove-Item -LiteralPath $stagePrt -Force -ErrorAction SilentlyContinue
    }

    Write-Info "Conversion completed: $resolvedOutput"
    Write-Info "Log dir: $jobDir"
}
catch {
    Write-Fail $_.Exception.Message
    exit 1
}
