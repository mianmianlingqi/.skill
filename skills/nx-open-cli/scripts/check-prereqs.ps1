param(
    [string]$NxRoot,
    [string]$ProjectPath,
    [switch]$Json
)

$ErrorActionPreference = "Stop"
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

function Resolve-NxRoot {
    param([string]$PreferredRoot)

    $candidates = @(
        $PreferredRoot,
        $env:UGII_BASE_DIR,
        'E:\software\NX2506',
        'C:\Program Files\Siemens\NX'
    ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            return (Resolve-Path -LiteralPath $candidate).Path
        }
    }

    return $null
}

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillRoot = Split-Path -Parent $scriptRoot
$toolRoot = Join-Path $skillRoot 'assets\nx-open-cli'
$projectFile = Join-Path $toolRoot 'src\NxOpenCli\NxOpenCli.csproj'
$resolvedNxRoot = Resolve-NxRoot -PreferredRoot $NxRoot
$ugrafPath = if ($resolvedNxRoot) { Join-Path $resolvedNxRoot 'NXBIN\ugraf.exe' } else { $null }

$issues = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

if (-not $resolvedNxRoot) {
    $issues.Add('未解析到 NX 安装目录。请传入 -NxRoot，或先设置 UGII_BASE_DIR。')
}
elseif (-not (Test-Path -LiteralPath $ugrafPath)) {
    $warnings.Add("已找到 NX 根目录，但未发现预期的 ugraf.exe：$ugrafPath")
}

if (-not (Test-Path -LiteralPath $toolRoot)) {
    $issues.Add("未找到 skill 内置工具目录：$toolRoot")
}

if (-not (Test-Path -LiteralPath $projectFile)) {
    $issues.Add("未找到内部 CLI 工程文件：$projectFile")
}

if (-not [string]::IsNullOrWhiteSpace($ProjectPath) -and -not (Test-Path -LiteralPath $ProjectPath)) {
    $issues.Add("目标模型文件不存在：$ProjectPath")
}

$processes = @('ugraf', 'ugraf64', 'run_journal') | ForEach-Object {
    try {
        $count = (Get-Process -Name $_ -ErrorAction Stop | Measure-Object).Count
    }
    catch {
        $count = 0
    }

    [pscustomobject]@{
        Name = $_
        Count = $count
    }
} | Where-Object { $_.Count -gt 0 }

$report = [pscustomobject]@{
    Ok = ($issues.Count -eq 0)
    ResolvedNxRoot = $resolvedNxRoot
    UgrafPath = $ugrafPath
    ToolRoot = $toolRoot
    ProjectFile = $projectFile
    ProjectPath = $ProjectPath
    RunningProcesses = $processes
    Issues = $issues
    Warnings = $warnings
}

if ($Json) {
    $report | ConvertTo-Json -Depth 6
    exit 0
}

Write-Host 'NX Open CLI 可用化预检结果' -ForegroundColor Cyan
Write-Host "NX 根目录：$resolvedNxRoot"
Write-Host "工具目录：$toolRoot"

if (-not [string]::IsNullOrWhiteSpace($ProjectPath)) {
    Write-Host "目标文件：$ProjectPath"
}

if ($warnings.Count -gt 0) {
    Write-Host '警告：' -ForegroundColor Yellow
    $warnings | ForEach-Object { Write-Host "- $_" -ForegroundColor Yellow }
}

if ($issues.Count -gt 0) {
    Write-Host '问题：' -ForegroundColor Red
    $issues | ForEach-Object { Write-Host "- $_" -ForegroundColor Red }
    exit 1
}

Write-Host '预检通过。' -ForegroundColor Green


