param(
  [Parameter(Mandatory = $true)]
  [ValidateSet('start-dev', 'health', 'current', 'generate', 'create-paper', 'active-paper', 'export-word', 'raw')]
  [string]$Action,

  [string]$BaseUrl = $env:AI_MATH_SKILL_BASE_URL,
  [string]$RuntimeFile,
  [string]$Json,
  [string]$JsonFile,
  [string]$Path,
  [string]$Method,
  [string]$ProjectRoot = 'A:\project\the_ai_math_teacher_revised - cn',
  [int]$StartupTimeoutSec = 90,
  [switch]$AutoStartDev,
  [switch]$ForceStartDev
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-AppDisplayName {
  return [string]::Concat([char[]](65, 73, 25968, 23398, 32769, 24072))
}

function Get-DefaultRuntimeFileCandidates {
  $localAppData = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $env:USERPROFILE 'AppData\Local' }
  $appDisplayName = Get-AppDisplayName
  $candidates = @(
    (Join-Path $localAppData (Join-Path $appDisplayName 'runtime\codex-skill-endpoint.json')),
    (Join-Path $localAppData 'AI鏁板鑰佸笀\runtime\codex-skill-endpoint.json')
  )

  return $candidates | Select-Object -Unique
}

function Get-DefaultRuntimeFile {
  $candidates = Get-DefaultRuntimeFileCandidates

  foreach ($candidate in $candidates) {
    if (Test-Path -LiteralPath $candidate) {
      return $candidate
    }
  }

  return $candidates[0]
}

function Resolve-RuntimeFilePath {
  param(
    [string]$InputRuntimeFile
  )

  if ($InputRuntimeFile) {
    return $InputRuntimeFile
  }

  if ($env:AI_MATH_SKILL_RUNTIME_FILE) {
    return $env:AI_MATH_SKILL_RUNTIME_FILE
  }

  return (Get-DefaultRuntimeFile)
}

function Read-RuntimeInfo {
  param(
    [string]$InputRuntimeFile
  )

  if (-not (Test-Path -LiteralPath $InputRuntimeFile)) {
    return $null
  }

  try {
    $runtime = Get-Content -LiteralPath $InputRuntimeFile -Raw | ConvertFrom-Json
    if (-not $runtime.baseUrl) {
      return $null
    }
    return $runtime
  }
  catch {
    return $null
  }
}

function Test-HealthEndpoint {
  param(
    [string]$InputBaseUrl
  )

  if (-not $InputBaseUrl) {
    return $false
  }

  try {
    $response = Invoke-RestMethod -Method 'GET' -Uri ($InputBaseUrl.TrimEnd('/') + '/health') -ContentType 'application/json; charset=utf-8' -TimeoutSec 3
    return ($response.success -eq $true -and $response.data.status -eq 'ok')
  }
  catch {
    return $false
  }
}

function Start-AiMathTeacherDev {
  param(
    [string]$InputProjectRoot
  )

  if (-not (Test-Path -LiteralPath $InputProjectRoot)) {
    throw ('Project root not found: ' + $InputProjectRoot)
  }

  $packageJson = Join-Path $InputProjectRoot 'package.json'
  if (-not (Test-Path -LiteralPath $packageJson)) {
    throw ('package.json not found under project root: ' + $InputProjectRoot)
  }

  return Start-Process `
    -FilePath 'powershell' `
    -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', 'npm run electron:dev') `
    -WorkingDirectory $InputProjectRoot `
    -WindowStyle Hidden `
    -PassThru
}

function Wait-ForRuntimeReady {
  param(
    [string]$InputRuntimeFile,
    [int]$TimeoutSec
  )

  $deadline = (Get-Date).AddSeconds($TimeoutSec)

  while ((Get-Date) -lt $deadline) {
    $runtime = Read-RuntimeInfo -InputRuntimeFile $InputRuntimeFile
    if ($runtime -and (Test-HealthEndpoint -InputBaseUrl ([string]$runtime.baseUrl))) {
      return $runtime
    }

    Start-Sleep -Milliseconds 1000
  }

  throw ('Timed out waiting for runtime file or health endpoint: ' + $InputRuntimeFile)
}

function Ensure-DevRuntime {
  param(
    [string]$InputProjectRoot,
    [string]$InputRuntimeFile,
    [int]$TimeoutSec,
    [bool]$ShouldForceStart
  )

  $existingRuntime = Read-RuntimeInfo -InputRuntimeFile $InputRuntimeFile
  if (-not $ShouldForceStart -and $existingRuntime -and (Test-HealthEndpoint -InputBaseUrl ([string]$existingRuntime.baseUrl))) {
    return [pscustomobject]@{
      started = $false
      runtime = $existingRuntime
      processId = $null
      runtimeFile = $InputRuntimeFile
    }
  }

  $process = Start-AiMathTeacherDev -InputProjectRoot $InputProjectRoot
  $runtime = Wait-ForRuntimeReady -InputRuntimeFile $InputRuntimeFile -TimeoutSec $TimeoutSec

  return [pscustomobject]@{
    started = $true
    runtime = $runtime
    processId = $process.Id
    runtimeFile = $InputRuntimeFile
  }
}

function Resolve-BaseUrl {
  param(
    [string]$InputBaseUrl,
    [string]$InputRuntimeFile,
    [bool]$ShouldAutoStartDev,
    [string]$InputProjectRoot,
    [int]$TimeoutSec
  )

  if ($InputBaseUrl) {
    return $InputBaseUrl.TrimEnd('/')
  }

  $runtime = Read-RuntimeInfo -InputRuntimeFile $InputRuntimeFile
  if ($runtime) {
    return ([string]$runtime.baseUrl).TrimEnd('/')
  }

  if ($ShouldAutoStartDev) {
    $ensured = Ensure-DevRuntime -InputProjectRoot $InputProjectRoot -InputRuntimeFile $InputRuntimeFile -TimeoutSec $TimeoutSec -ShouldForceStart $false
    return ([string]$ensured.runtime.baseUrl).TrimEnd('/')
  }

  throw 'Missing BaseUrl. Pass -BaseUrl or -RuntimeFile, set AI_MATH_SKILL_BASE_URL, or use -AutoStartDev.'
}

function Resolve-Request {
  param(
    [string]$ResolvedBaseUrl,
    [string]$SelectedAction,
    [string]$RawPath,
    [string]$RawMethod
  )

  switch ($SelectedAction) {
    'health' {
      return @{
        Method = 'GET'
        Uri = ($ResolvedBaseUrl + '/health')
      }
    }
    'current' {
      return @{
        Method = 'GET'
        Uri = ($ResolvedBaseUrl + '/problems/current')
      }
    }
    'generate' {
      return @{
        Method = 'POST'
        Uri = ($ResolvedBaseUrl + '/problems/generate')
      }
    }
    'create-paper' {
      return @{
        Method = 'POST'
        Uri = ($ResolvedBaseUrl + '/papers/create-from-current')
      }
    }
    'active-paper' {
      return @{
        Method = 'GET'
        Uri = ($ResolvedBaseUrl + '/papers/active')
      }
    }
    'export-word' {
      return @{
        Method = 'POST'
        Uri = ($ResolvedBaseUrl + '/papers/export-word')
      }
    }
    'raw' {
      if (-not $RawPath) {
        throw 'Action=raw requires -Path.'
      }

      $resolvedMethod = if ($RawMethod) { $RawMethod.ToUpperInvariant() } else { 'GET' }
      return @{
        Method = $resolvedMethod
        Uri = ($ResolvedBaseUrl + '/' + $RawPath.TrimStart('/'))
      }
    }
    default {
      throw ('Unsupported action: ' + $SelectedAction)
    }
  }
}

function Resolve-RequestBody {
  param(
    [string]$InlineJson,
    [string]$InputJsonFile
  )

  if ($InputJsonFile) {
    if (-not (Test-Path -LiteralPath $InputJsonFile)) {
      throw ('JSON file not found: ' + $InputJsonFile)
    }

    return Get-Content -LiteralPath $InputJsonFile -Raw
  }

  if ($InlineJson) {
    return $InlineJson
  }

  return '{}'
}

$resolvedRuntimeFile = Resolve-RuntimeFilePath -InputRuntimeFile $RuntimeFile

if ($Action -eq 'start-dev') {
  $devState = Ensure-DevRuntime `
    -InputProjectRoot $ProjectRoot `
    -InputRuntimeFile $resolvedRuntimeFile `
    -TimeoutSec $StartupTimeoutSec `
    -ShouldForceStart $ForceStartDev.IsPresent

  [pscustomobject]@{
    success = $true
    started = $devState.started
    processId = $devState.processId
    runtimeFile = $devState.runtimeFile
    runtime = $devState.runtime
  } | ConvertTo-Json -Depth 20

  exit 0
}

$resolvedBaseUrl = Resolve-BaseUrl `
  -InputBaseUrl $BaseUrl `
  -InputRuntimeFile $resolvedRuntimeFile `
  -ShouldAutoStartDev $AutoStartDev.IsPresent `
  -InputProjectRoot $ProjectRoot `
  -TimeoutSec $StartupTimeoutSec

$request = Resolve-Request -ResolvedBaseUrl $resolvedBaseUrl -SelectedAction $Action -RawPath $Path -RawMethod $Method

try {
  if ($request.Method -eq 'GET') {
    $response = Invoke-RestMethod -Method $request.Method -Uri $request.Uri -ContentType 'application/json; charset=utf-8'
  }
  else {
    $body = Resolve-RequestBody -InlineJson $Json -InputJsonFile $JsonFile
    $response = Invoke-RestMethod -Method $request.Method -Uri $request.Uri -ContentType 'application/json; charset=utf-8' -Body $body
  }

  $response | ConvertTo-Json -Depth 20
}
catch {
  $message = $_.Exception.Message
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) {
    $message = $_.ErrorDetails.Message
  }

  throw ('AI Math Teacher local API call failed: ' + $message)
}
