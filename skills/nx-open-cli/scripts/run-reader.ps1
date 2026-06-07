param(
    [string]$Configuration = "Debug",
    [string]$NxRoot,
    [switch]$BuildFirst,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CliArgs
)

$ErrorActionPreference = "Stop"
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillRoot = Split-Path -Parent $scriptRoot
$toolRoot = Join-Path $skillRoot 'assets\nx-open-cli'
$exePath = Join-Path $toolRoot "src\NxOpenCli\bin\$Configuration\net8.0\NxOpenCli.exe"
$buildScript = Join-Path $scriptRoot 'build-reader.ps1'
$journalScript = Join-Path $scriptRoot 'run-nxopen-journal.ps1'

if ($CliArgs.Count -eq 1 -and $CliArgs[0] -match ',') {
    $CliArgs = $CliArgs[0].Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' }
}

$useNxOpenJournal = $false
$positionals = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $CliArgs.Count; $i++) {
    $token = $CliArgs[$i]
    if ($token -like '--*') {
        if ($token -in @('--json', '--apply')) {
            continue
        }

        if (($i + 1) -lt $CliArgs.Count -and $CliArgs[$i + 1] -notlike '--*') {
            $i++
        }
        continue
    }

    $positionals.Add($token)
}

if ($positionals.Count -ge 1) {
    $first = $positionals[0].ToLowerInvariant()
    if ($first -eq 'doctor') {
        $useNxOpenJournal = $true
    }
    elseif ($positionals.Count -ge 2 -and $first -eq 'session' -and $positionals[1].ToLowerInvariant() -eq 'info') {
        $useNxOpenJournal = $true
    }
    elseif ($CliArgs -contains '--apply') {
        $useNxOpenJournal = $true
    }
    elseif ($positionals.Count -ge 2 -and $first -eq 'component' -and $positionals[1].ToLowerInvariant() -in @('pose', 'list')) {
        $useNxOpenJournal = $true
    }
}

if ($useNxOpenJournal) {
    & $journalScript -NxRoot $NxRoot -CliArgs $CliArgs
    if ($LASTEXITCODE -ne 0) {
        throw "真实 NX Open journal 执行失败，退出码：$LASTEXITCODE"
    }
    return
}

if ($BuildFirst -or -not (Test-Path -LiteralPath $exePath)) {
    & $buildScript -Configuration $Configuration -NxRoot $NxRoot
}

if (-not (Test-Path -LiteralPath $exePath)) {
    throw "未找到内部 CLI 可执行文件：$exePath"
}

Write-Host '正在运行统一 NX C# CLI...' -ForegroundColor Cyan
Write-Host "可执行文件：$exePath"
if ($CliArgs.Count -gt 0) {
    Write-Host ("参数：{0}" -f ($CliArgs -join ' '))
}

& $exePath @CliArgs

if ($LASTEXITCODE -ne 0) {
    throw "内部 CLI 执行失败，退出码：$LASTEXITCODE"
}





