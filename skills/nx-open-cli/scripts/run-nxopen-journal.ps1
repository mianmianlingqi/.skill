param(
    [string]$NxRoot,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CliArgs
)

$ErrorActionPreference = "Stop"
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillRoot = Split-Path -Parent $scriptRoot
$journalPath = Join-Path $skillRoot 'assets\nx-open-cli\journals\NxOpenCliJournal.cs'
$checkScript = Join-Path $scriptRoot 'check-prereqs.ps1'

$preflightJson = & $checkScript -NxRoot $NxRoot -Json
$preflight = $preflightJson | ConvertFrom-Json
if (-not $preflight.Ok) {
    throw "NX 环境预检未通过，请先修复后再运行真实 NX Open journal。"
}

$resolvedNxRoot = $preflight.ResolvedNxRoot
$runJournalPath = Join-Path $resolvedNxRoot 'NXBIN\run_journal.exe'
if (-not (Test-Path -LiteralPath $runJournalPath)) {
    throw "未找到 run_journal.exe：$runJournalPath"
}

if (-not (Test-Path -LiteralPath $journalPath)) {
    throw "未找到 NX Open journal 源文件：$journalPath"
}

$outFile = Join-Path ([System.IO.Path]::GetTempPath()) ("nx-open-cli_" + [System.Guid]::NewGuid().ToString("N") + ".json")
$allArgs = @($journalPath, '-args', '--out', $outFile)
$allArgs += $CliArgs

& $runJournalPath @allArgs
$exitCode = $LASTEXITCODE

if (Test-Path -LiteralPath $outFile) {
    Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
    Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}

if ($exitCode -ne 0) {
    throw "run_journal 执行失败，退出码：$exitCode"
}

