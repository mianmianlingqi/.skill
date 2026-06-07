param(
    [string]$Configuration = "Debug",
    [string]$NxRoot
)

$ErrorActionPreference = "Stop"
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$skillRoot = Split-Path -Parent $scriptRoot
$toolRoot = Join-Path $skillRoot 'assets\nx-open-cli'
$solutionPath = Join-Path $toolRoot 'NxOpenCli.sln'
$checkScript = Join-Path $scriptRoot 'check-prereqs.ps1'

if (-not (Test-Path -LiteralPath $solutionPath)) {
    throw "内部解决方案不存在：$solutionPath"
}

$preflightJson = & $checkScript -NxRoot $NxRoot -Json
$preflight = $preflightJson | ConvertFrom-Json
if (-not $preflight.Ok) {
    throw "预检未通过，请先运行 check-prereqs.ps1 修复环境问题。"
}

$buildArgs = @(
    'build',
    $solutionPath,
    '-c',
    $Configuration
)

Write-Host '正在构建统一 NX C# CLI...' -ForegroundColor Cyan
Write-Host "解决方案：$solutionPath"
Write-Host "NX 根目录：$($preflight.ResolvedNxRoot)"

& dotnet @buildArgs

if ($LASTEXITCODE -ne 0) {
    throw "dotnet build 失败，退出码：$LASTEXITCODE"
}

Write-Host '构建完成。' -ForegroundColor Green


