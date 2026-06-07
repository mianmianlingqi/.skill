Set-StrictMode -Version 2.0

function ConvertTo-AutoCadSkillJson {
    param(
        [Parameter(Mandatory)]
        [object]$Value
    )

    $Value | ConvertTo-Json -Depth 12 -Compress
}

function Invoke-AutoCadComWithRetry {
    param(
        [Parameter(Mandatory)]
        [scriptblock]$Action,

        [string]$ActionName = 'AutoCAD COM 操作',

        [int]$RetryCount = 8
    )

    $lastError = $null
    for ($attempt = 1; $attempt -le $RetryCount; $attempt++) {
        try {
            return & $Action
        }
        catch {
            $lastError = $_.Exception.Message
            if ($attempt -ge $RetryCount) {
                throw "$ActionName 失败：$lastError"
            }

            Start-Sleep -Milliseconds (250 * $attempt)
        }
    }
}

function New-AutoCadPointArray {
    param(
        [Parameter(Mandatory)]
        [double]$X,

        [Parameter(Mandatory)]
        [double]$Y,

        [double]$Z = 0.0
    )

    $point = New-Object 'double[]' 3
    $point[0] = $X
    $point[1] = $Y
    $point[2] = $Z
    Write-Output -NoEnumerate $point
}

function New-AutoCadLwPolylinePointArray {
    param(
        [Parameter(Mandatory)]
        [double[]]$Values
    )

    $points = New-Object 'double[]' $Values.Count
    for ($index = 0; $index -lt $Values.Count; $index++) {
        $points[$index] = $Values[$index]
    }

    Write-Output -NoEnumerate $points
}

function Add-AutoCadWindowHelperType {
    if ('AutoCadSkillWindowHelper' -as [type]) {
        return
    }

    $source = @'
using System;
using System.Text;
using System.Runtime.InteropServices;

public class AutoCadSkillWindowHelper
{
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr SendMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    public static string GetText(IntPtr hWnd)
    {
        var builder = new StringBuilder(512);
        GetWindowText(hWnd, builder, builder.Capacity);
        return builder.ToString();
    }
}
'@

    Add-Type -TypeDefinition $source
}

function Close-AutoCadDwgAssociationDialog {
    Add-AutoCadWindowHelperType

    $closedTitles = New-Object System.Collections.Generic.List[string]
    [AutoCadSkillWindowHelper]::EnumWindows({
        param($handle, $lParam)

        if (-not [AutoCadSkillWindowHelper]::IsWindowVisible($handle)) {
            return $true
        }

        $title = [AutoCadSkillWindowHelper]::GetText($handle)
        if ($title -like '*DWG*关联*' -or $title -like '*DWG*關聯*') {
            [AutoCadSkillWindowHelper]::SendMessage($handle, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
            $closedTitles.Add($title) | Out-Null
        }

        return $true
    }, [IntPtr]::Zero) | Out-Null

    if ($closedTitles.Count -gt 0) {
        Start-Sleep -Milliseconds 800
    }

    return $closedTitles.ToArray()
}

function Get-AutoCadComApplication {
    param(
        [string]$CadProgId = 'AutoCAD.Application',
        [bool]$Visible = $true
    )

    $application = $null
    try {
        $application = [Runtime.InteropServices.Marshal]::GetActiveObject($CadProgId)
    }
    catch {
        try {
            $application = New-Object -ComObject $CadProgId
        }
        catch {
            throw "无法连接或创建 AutoCAD COM：$CadProgId。$($_.Exception.Message)"
        }
    }

    try {
        $application.Visible = $Visible
    }
    catch {
    }

    return $application
}

function Get-AutoCadComSession {
    param(
        [string]$CadProgId = 'AutoCAD.Application',
        [bool]$Visible = $true,
        [int]$RetryCount = 8,
        [bool]$NewDocument = $false
    )

    $closedDialogs = Close-AutoCadDwgAssociationDialog
    $application = Get-AutoCadComApplication -CadProgId $CadProgId -Visible $Visible

    $lastError = $null
    for ($attempt = 1; $attempt -le $RetryCount; $attempt++) {
        try {
            $closedDialogs += Close-AutoCadDwgAssociationDialog
            $document = $null
            if ($NewDocument) {
                $document = Invoke-AutoCadComWithRetry -Action { $application.Documents.Add() } -ActionName '新建 AutoCAD 图纸'
            }
            else {
                try {
                    $document = $application.ActiveDocument
                }
                catch {
                }

                if ($null -eq $document) {
                    $document = Invoke-AutoCadComWithRetry -Action { $application.Documents.Add() } -ActionName '新建 AutoCAD 图纸'
                }
            }

            if ($null -eq $document) {
                throw 'AutoCAD 当前没有可用活动图纸。'
            }

            $modelSpace = $document.ModelSpace
            if ($null -eq $modelSpace) {
                throw 'AutoCAD 新图纸的 ModelSpace 尚未初始化完成。'
            }

            return [pscustomobject]@{
                Application = $application
                Document = $document
                ModelSpace = $modelSpace
                ClosedDialogs = @($closedDialogs)
            }
        }
        catch {
            $lastError = $_.Exception.Message
            Start-Sleep -Milliseconds (400 * $attempt)
        }
    }

    throw "无法获取 AutoCAD 活动文档或模型空间：$lastError"
}

function Get-AutoCadOpenedDocumentSession {
    param(
        [Parameter(Mandatory)]
        [string]$OpenPath,

        [string]$CadProgId = 'AutoCAD.Application',

        [bool]$Visible = $true,

        [int]$RetryCount = 8
    )

    $resolvedPath = [System.IO.Path]::GetFullPath($OpenPath)
    $closedDialogs = Close-AutoCadDwgAssociationDialog
    $application = Get-AutoCadComApplication -CadProgId $CadProgId -Visible $Visible

    $lastError = $null
    for ($attempt = 1; $attempt -le $RetryCount; $attempt++) {
        try {
            $closedDialogs += Close-AutoCadDwgAssociationDialog
            $document = $null

            foreach ($candidate in @($application.Documents)) {
                try {
                    if ([string]::Equals([System.IO.Path]::GetFullPath([string]$candidate.FullName), $resolvedPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                        $document = $candidate
                        break
                    }
                }
                catch {
                }
            }

            if ($null -eq $document) {
                $document = Invoke-AutoCadComWithRetry -Action { $application.Documents.Open($resolvedPath) } -ActionName "打开 AutoCAD 图纸 $resolvedPath"
            }

            Invoke-AutoCadComWithRetry -Action { $document.Activate() } -ActionName "激活 AutoCAD 图纸 $resolvedPath" | Out-Null

            return [pscustomobject]@{
                Application = $application
                Document = $document
                ModelSpace = $document.ModelSpace
                ClosedDialogs = @($closedDialogs)
            }
        }
        catch {
            $lastError = $_.Exception.Message
            Start-Sleep -Milliseconds (400 * $attempt)
        }
    }

    throw "无法打开 AutoCAD 图纸：$resolvedPath。$lastError"
}

function Ensure-AutoCadLayer {
    param(
        [Parameter(Mandatory)]
        [object]$Document,

        [Parameter(Mandatory)]
        [string]$Name,

        [int]$ColorIndex = 7
    )

    if ([string]::IsNullOrWhiteSpace($Name)) {
        return $null
    }

    $layer = $null
    try {
        $layer = Invoke-AutoCadComWithRetry -Action { $Document.Layers.Item($Name) } -ActionName "读取图层 $Name"
    }
    catch {
        $layer = Invoke-AutoCadComWithRetry -Action { $Document.Layers.Add($Name) } -ActionName "创建图层 $Name"
    }

    try {
        $layer.Color = $ColorIndex
    }
    catch {
    }

    return $layer
}

function Set-AutoCadEntityCommonProperties {
    param(
        [Parameter(Mandatory)]
        [object]$Entity,

        [Parameter(Mandatory)]
        [object]$Document,

        [Parameter(Mandatory)]
        [object]$EntityInput
    )

    if ($EntityInput.PSObject.Properties.Match('layer').Count -gt 0 -and -not [string]::IsNullOrWhiteSpace([string]$EntityInput.layer)) {
        Ensure-AutoCadLayer -Document $Document -Name ([string]$EntityInput.layer) -ColorIndex 7 | Out-Null
        Invoke-AutoCadComWithRetry -Action { $Entity.Layer = [string]$EntityInput.layer } -ActionName "设置对象图层 $($EntityInput.layer)" | Out-Null
    }

    if ($EntityInput.PSObject.Properties.Match('colorIndex').Count -gt 0 -and $null -ne $EntityInput.colorIndex) {
        Invoke-AutoCadComWithRetry -Action { $Entity.Color = [int]$EntityInput.colorIndex } -ActionName "设置对象颜色 $($EntityInput.colorIndex)" | Out-Null
    }

    try {
        Invoke-AutoCadComWithRetry -Action { $Entity.Update() } -ActionName '刷新对象' | Out-Null
    }
    catch {
    }
}

function Test-AutoCadPositiveNumber {
    param(
        [Parameter(Mandatory)]
        [object]$Value,

        [Parameter(Mandatory)]
        [string]$Name
    )

    [double]$parsed = 0
    if ($null -eq $Value -or -not [double]::TryParse([string]$Value, [ref]$parsed) -or $parsed -le 0) {
        throw "$Name 必须是大于 0 的数字。"
    }
}

function Test-AutoCadPoint3 {
    param(
        [Parameter(Mandatory)]
        [object]$Value,

        [Parameter(Mandatory)]
        [string]$Name
    )

    if ($null -eq $Value -or @($Value).Count -ne 3) {
        throw "$Name 必须包含 3 个数字。"
    }

    foreach ($coordinate in @($Value)) {
        [double]$parsed = 0
        if (-not [double]::TryParse([string]$coordinate, [ref]$parsed)) {
            throw "$Name 必须包含 3 个数字。"
        }
    }
}

function Test-AutoCadOperation {
    param(
        [Parameter(Mandatory)]
        [object]$Operation
    )

    if ($Operation.schema -ne 'autocad.operation.v1') {
        throw 'schema 必须是 autocad.operation.v1。'
    }

    if ([string]::IsNullOrWhiteSpace([string]$Operation.operationId)) {
        throw 'operationId 不能为空。'
    }

    if ($Operation.capability -eq 'document.create') {
        return
    }

    if ($null -eq $Operation.input) {
        throw 'input 不能为空。'
    }

    if ($Operation.capability -eq 'document.open') {
        Test-AutoCadDocumentOpenInput -InputData $Operation.input
        return
    }

    if ($Operation.capability -eq 'primitive.create') {
        Test-AutoCadPrimitiveInput -InputData $Operation.input
        return
    }

    if ($Operation.capability -eq 'primitive.batch') {
        $items = @($Operation.input.operations)
        if ($items.Count -le 0) {
            throw 'primitive.batch 必须提供 input.operations 数组。'
        }

        foreach ($item in $items) {
            Test-AutoCadPrimitiveInput -InputData $item
        }

        return
    }

    throw "当前仅支持 capability=document.create、document.open、primitive.create 或 primitive.batch，收到：$($Operation.capability)"
}

function Test-AutoCadDocumentOpenInput {
    param(
        [Parameter(Mandatory)]
        [object]$InputData
    )

    if ($InputData.PSObject.Properties.Match('path').Count -le 0 -or [string]::IsNullOrWhiteSpace([string]$InputData.path)) {
        throw 'document.open 必须提供 input.path。'
    }

    $resolvedPath = [System.IO.Path]::GetFullPath([string]$InputData.path)
    if (-not (Test-Path -LiteralPath $resolvedPath)) {
        throw "要打开的 DWG 文件不存在：$resolvedPath"
    }
}

function Test-AutoCadPrimitiveInput {
    param(
        [Parameter(Mandatory)]
        [object]$InputData
    )

    if ($inputData.primitiveType -notin @('Line', 'Rectangle', 'Circle', 'Text')) {
        throw 'primitiveType 必须是 Line、Rectangle、Circle 或 Text。'
    }

    Test-AutoCadPoint3 -Value $inputData.basePoint -Name 'basePoint'

    switch ($inputData.primitiveType) {
        'Line' {
            $hasLength = $inputData.PSObject.Properties.Match('length').Count -gt 0
            $hasEndPoint = $inputData.PSObject.Properties.Match('endPoint').Count -gt 0
            $hasDelta = $inputData.PSObject.Properties.Match('delta').Count -gt 0

            if (-not ($hasLength -or $hasEndPoint -or $hasDelta)) {
                throw 'Line 必须提供 length、endPoint 或 delta。'
            }

            if ($hasLength) {
                Test-AutoCadPositiveNumber -Value $inputData.length -Name 'length'
            }

            if ($hasEndPoint) {
                Test-AutoCadPoint3 -Value $inputData.endPoint -Name 'endPoint'
            }

            if ($hasDelta) {
                Test-AutoCadPoint3 -Value $inputData.delta -Name 'delta'
            }
        }
        'Rectangle' {
            Test-AutoCadPositiveNumber -Value $inputData.width -Name 'width'
            Test-AutoCadPositiveNumber -Value $inputData.height -Name 'height'
        }
        'Circle' {
            if ($inputData.PSObject.Properties.Match('radius').Count -gt 0) {
                Test-AutoCadPositiveNumber -Value $inputData.radius -Name 'radius'
            }
            elseif ($inputData.PSObject.Properties.Match('diameter').Count -gt 0) {
                Test-AutoCadPositiveNumber -Value $inputData.diameter -Name 'diameter'
            }
            else {
                throw 'Circle 必须提供 radius 或 diameter。'
            }
        }
        'Text' {
            if ([string]::IsNullOrWhiteSpace([string]$inputData.textContent)) {
                throw 'textContent 不能为空。'
            }

            Test-AutoCadPositiveNumber -Value $inputData.textHeight -Name 'textHeight'
        }
    }
}

function New-AutoCadDryRunPlan {
    param(
        [Parameter(Mandatory)]
        [object]$Operation
    )

    if ($Operation.capability -eq 'document.create') {
        return [pscustomobject]@{
            OperationId = $Operation.operationId
            Capability = $Operation.capability
            Action = 'CreateNewDrawing'
        }
    }

    $inputData = $Operation.input
    if ($Operation.capability -eq 'document.open') {
        return [pscustomobject]@{
            OperationId = $Operation.operationId
            Capability = $Operation.capability
            Action = 'OpenDrawing'
            Path = [System.IO.Path]::GetFullPath([string]$inputData.path)
        }
    }

    if ($Operation.capability -eq 'primitive.batch') {
        return [pscustomobject]@{
            OperationId = $Operation.operationId
            Capability = $Operation.capability
            PrimitiveType = 'Batch'
            ItemCount = @($inputData.operations).Count
            Items = @($inputData.operations)
        }
    }

    $basePoint = @($inputData.basePoint)
    return [pscustomobject]@{
        OperationId = $Operation.operationId
        Capability = $Operation.capability
        PrimitiveType = $inputData.primitiveType
        BasePoint = $basePoint
        Layer = if ($inputData.PSObject.Properties.Match('layer').Count -gt 0) { $inputData.layer } else { $null }
        ColorIndex = if ($inputData.PSObject.Properties.Match('colorIndex').Count -gt 0) { $inputData.colorIndex } else { $null }
        Input = $inputData
    }
}

function Invoke-AutoCadPrimitiveCreate {
    param(
        [Parameter(Mandatory)]
        [object]$Document,

        [Parameter(Mandatory)]
        [object]$ModelSpace,

        [Parameter(Mandatory)]
        [object]$Operation
    )

    $inputData = $Operation.input
    $basePoint = @($inputData.basePoint)
    $x = [double]$basePoint[0]
    $y = [double]$basePoint[1]
    $z = [double]$basePoint[2]
    $created = New-Object System.Collections.Generic.List[object]

    switch ($inputData.primitiveType) {
        'Line' {
            $startPoint = New-AutoCadPointArray -X $x -Y $y -Z $z
            if ($inputData.PSObject.Properties.Match('endPoint').Count -gt 0) {
                $endValues = @($inputData.endPoint)
                $endPoint = New-AutoCadPointArray -X ([double]$endValues[0]) -Y ([double]$endValues[1]) -Z ([double]$endValues[2])
            }
            elseif ($inputData.PSObject.Properties.Match('delta').Count -gt 0) {
                $deltaValues = @($inputData.delta)
                $endPoint = New-AutoCadPointArray -X ($x + [double]$deltaValues[0]) -Y ($y + [double]$deltaValues[1]) -Z ($z + [double]$deltaValues[2])
            }
            else {
                $length = [double]$inputData.length
                $endPoint = New-AutoCadPointArray -X ($x + $length) -Y $y -Z $z
            }

            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddLine($startPoint, $endPoint) } -ActionName '创建直线'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'line' }) | Out-Null
        }
        'Rectangle' {
            $width = [double]$inputData.width
            $height = [double]$inputData.height
            # PowerShell COM 对 AddLightWeightPolyline 的点数组封送曾造成错误斜线；矩形默认使用 4 条直线保证几何正确。
            $p1 = New-AutoCadPointArray -X $x -Y $y -Z $z
            $p2 = New-AutoCadPointArray -X ($x + $width) -Y $y -Z $z
            $p3 = New-AutoCadPointArray -X ($x + $width) -Y ($y + $height) -Z $z
            $p4 = New-AutoCadPointArray -X $x -Y ($y + $height) -Z $z

            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddLine($p1, $p2) } -ActionName '创建矩形下边线'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'rectangle bottom line' }) | Out-Null

            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddLine($p2, $p3) } -ActionName '创建矩形右边线'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'rectangle right line' }) | Out-Null

            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddLine($p3, $p4) } -ActionName '创建矩形上边线'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'rectangle top line' }) | Out-Null

            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddLine($p4, $p1) } -ActionName '创建矩形左边线'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'rectangle left line' }) | Out-Null
        }
        'Circle' {
            if ($inputData.PSObject.Properties.Match('radius').Count -gt 0) {
                $radius = [double]$inputData.radius
            }
            else {
                $radius = [double]$inputData.diameter / 2.0
            }

            $centerPoint = New-AutoCadPointArray -X $x -Y $y -Z $z
            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddCircle($centerPoint, $radius) } -ActionName '创建圆'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'circle' }) | Out-Null
        }
        'Text' {
            $textPoint = New-AutoCadPointArray -X $x -Y $y -Z $z
            $textContent = [string]$inputData.textContent
            $textHeight = [double]$inputData.textHeight
            $entity = Invoke-AutoCadComWithRetry -Action { $ModelSpace.AddText($textContent, $textPoint, $textHeight) } -ActionName '创建文字'
            Set-AutoCadEntityCommonProperties -Entity $entity -Document $Document -EntityInput $inputData
            $created.Add([pscustomobject]@{ Type = $entity.ObjectName; Layer = $entity.Layer; Note = 'text' }) | Out-Null
        }
    }

    return $created.ToArray()
}

function Invoke-AutoCadBatchCreate {
    param(
        [Parameter(Mandatory)]
        [object]$Document,

        [Parameter(Mandatory)]
        [object]$ModelSpace,

        [Parameter(Mandatory)]
        [object]$Operation
    )

    $created = New-Object System.Collections.Generic.List[object]
    $items = @($Operation.input.operations)
    for ($index = 0; $index -lt $items.Count; $index++) {
        $item = $items[$index]
        $childId = if ($item.PSObject.Properties.Match('operationId').Count -gt 0 -and -not [string]::IsNullOrWhiteSpace([string]$item.operationId)) {
            [string]$item.operationId
        }
        else {
            "$($Operation.operationId)-item-$($index + 1)"
        }

        $childOperation = [pscustomobject]@{
            operationId = $childId
            capability = 'primitive.create'
            input = $item
        }

        $childCreated = Invoke-AutoCadPrimitiveCreate -Document $Document -ModelSpace $ModelSpace -Operation $childOperation
        foreach ($entityInfo in @($childCreated)) {
            $created.Add([pscustomobject]@{
                OperationId = $childId
                Type = $entityInfo.Type
                Layer = $entityInfo.Layer
                Note = $entityInfo.Note
            }) | Out-Null
        }
    }

    return $created.ToArray()
}

function Invoke-AutoCadSkillOperation {
    param(
        [Parameter(Mandatory)]
        [object]$Operation,

        [bool]$DryRun = $false,
        [string]$CadProgId = 'AutoCAD.Application',
        [string]$OutputPath,
        [bool]$Visible = $true,
        [bool]$NewDocument = $false
    )

    $stage = 'validate'
    $startedAt = Get-Date

    try {
        Test-AutoCadOperation -Operation $Operation
        $plan = New-AutoCadDryRunPlan -Operation $Operation

        if ($DryRun) {
            return [pscustomobject]@{
                Status = 'DryRunSuccess'
                ExitCode = 0
                Stage = 'dryrun'
                OperationId = $Operation.operationId
                Plan = $plan
                CreatedCount = 0
                OutputPath = $OutputPath
                DurationMs = [int]((Get-Date) - $startedAt).TotalMilliseconds
            }
        }

        $stage = 'connect'
        if ($Operation.capability -eq 'document.open') {
            $session = Get-AutoCadOpenedDocumentSession -OpenPath ([string]$Operation.input.path) -CadProgId $CadProgId -Visible $Visible
        }
        else {
            $shouldCreateNewDocument = $NewDocument -or $Operation.capability -eq 'document.create'
            $session = Get-AutoCadComSession -CadProgId $CadProgId -Visible $Visible -NewDocument $shouldCreateNewDocument
        }

        $stage = 'draw'
        if ($Operation.capability -eq 'document.create' -or $Operation.capability -eq 'document.open') {
            $created = @()
        }
        elseif ($Operation.capability -eq 'primitive.batch') {
            $created = Invoke-AutoCadBatchCreate -Document $session.Document -ModelSpace $session.ModelSpace -Operation $Operation
        }
        else {
            $created = Invoke-AutoCadPrimitiveCreate -Document $session.Document -ModelSpace $session.ModelSpace -Operation $Operation
        }
        try {
            $session.Document.Regen(1)
        }
        catch {
        }

        try {
            $session.Application.ZoomExtents()
        }
        catch {
        }

        $stage = 'save'
        if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
            $parent = Split-Path -Parent $OutputPath
            if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path -LiteralPath $parent)) {
                New-Item -ItemType Directory -Force -Path $parent | Out-Null
            }

            Invoke-AutoCadComWithRetry -Action { $session.Document.SaveAs($OutputPath) } -ActionName "保存图纸 $OutputPath" | Out-Null
        }

        return [pscustomobject]@{
            Status = 'Success'
            ExitCode = 0
            Stage = 'completed'
            OperationId = $Operation.operationId
            CreatedCount = @($created).Count
            CreatedObjects = @($created)
            DocumentName = $session.Document.Name
            DocumentPath = $session.Document.FullName
            OutputPath = $OutputPath
            ClosedDialogs = @($session.ClosedDialogs)
            DurationMs = [int]((Get-Date) - $startedAt).TotalMilliseconds
        }
    }
    catch {
        return [pscustomobject]@{
            Status = 'Failed'
            ExitCode = switch ($stage) {
                'validate' { 2 }
                'connect' { 4 }
                'draw' { 6 }
                'save' { 7 }
                default { 1 }
            }
            Stage = $stage
            OperationId = if ($null -ne $Operation -and $Operation.PSObject.Properties.Match('operationId').Count -gt 0) { $Operation.operationId } else { $null }
            CreatedCount = 0
            ErrorMessage = $_.Exception.Message
            OutputPath = $OutputPath
            DurationMs = [int]((Get-Date) - $startedAt).TotalMilliseconds
        }
    }
}
