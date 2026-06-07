param(
  [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
  [string]$CodexSkillsRoot = (Join-Path $env:USERPROFILE '.codex\skills')
)

$ErrorActionPreference = 'Stop'
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$skillsRoot = Join-Path $RepoRoot 'skills'
if (-not (Test-Path -LiteralPath $skillsRoot)) {
  throw "Missing skills directory: $skillsRoot"
}

New-Item -ItemType Directory -Force -Path $CodexSkillsRoot | Out-Null

$skip = @('.system', 'backup', '_backup')
Get-ChildItem -Directory -LiteralPath $skillsRoot | Where-Object { $skip -notcontains $_.Name } | ForEach-Object {
  $name = $_.Name
  $source = $_.FullName
  $target = Join-Path $CodexSkillsRoot $name
  $skillFile = Join-Path $source 'SKILL.md'

  if (-not (Test-Path -LiteralPath $skillFile)) {
    Write-Warning "Skip $name because SKILL.md is missing."
    return
  }

  if (Test-Path -LiteralPath $target) {
    $item = Get-Item -LiteralPath $target -Force
    if ($item.LinkType -eq 'Junction' -or $item.LinkType -eq 'SymbolicLink') {
      Remove-Item -LiteralPath $target -Force
    } else {
      Write-Warning "Skip $name because target already exists and is not a link: $target"
      return
    }
  }

  New-Item -ItemType Junction -Path $target -Target $source | Out-Null
  Write-Output "Linked $name -> $source"
}

