[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$OperationPath,

    [string]$OutputPath,

    [string]$CadProgId = 'AutoCAD.Application',

    [switch]$DryRun,

    [bool]$Visible = $true,

    [switch]$NewDocument,

    [switch]$Pretty
)

$ErrorActionPreference = 'Stop'
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path -Path $scriptRoot -ChildPath 'autocad_skill_common.ps1')

try {
    if (-not (Test-Path -LiteralPath $OperationPath)) {
        throw "operation 文件不存在：$OperationPath"
    }

    $operation = Get-Content -Raw -Encoding UTF8 -LiteralPath $OperationPath | ConvertFrom-Json
    $result = Invoke-AutoCadSkillOperation -Operation $operation -DryRun ([bool]$DryRun) -CadProgId $CadProgId -OutputPath $OutputPath -Visible $Visible -NewDocument ([bool]$NewDocument)
}
catch {
    $result = [pscustomobject]@{
        Status = 'Failed'
        ExitCode = 2
        Stage = 'validate'
        OperationId = $null
        CreatedCount = 0
        ErrorMessage = $_.Exception.Message
        OutputPath = $OutputPath
        DurationMs = 0
    }
}

if ($Pretty) {
    $result | ConvertTo-Json -Depth 12
}
else {
    ConvertTo-AutoCadSkillJson -Value $result
}

exit ([int]$result.ExitCode)
