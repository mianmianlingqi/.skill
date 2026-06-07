[CmdletBinding()]
param(
    [ValidateSet('info', 'list-windows', 'focus', 'screenshot', 'ui-tree', 'send-keys')]
    [string]$Action = 'info',

    [string]$OutputPath,

    [string]$Keys,

    [ValidateRange(1, 8)]
    [int]$Depth = 3,

    [switch]$Json
)

$ErrorActionPreference = 'Stop'
$OutputEncoding = [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

Add-Type @'
using System;
using System.Runtime.InteropServices;

public static class Win32WindowTools {
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }
}
'@

function ConvertTo-Output {
    param([Parameter(Mandatory = $true)]$Value)

    if ($Json) {
        $Value | ConvertTo-Json -Depth 16
    }
    else {
        $Value
    }
}

function Get-ProcessSimulateWindows {
    $processes = Get-Process | Where-Object {
        $_.MainWindowHandle -ne 0 -and (
            $_.MainWindowTitle -match 'Process Simulate' -or
            $_.MainWindowTitle -match 'Tecnomatix' -or
            $_.ProcessName -match 'Process|Tecnomatix|Tx'
        )
    }

    foreach ($process in $processes) {
        [pscustomobject]@{
            ProcessId = $process.Id
            ProcessName = $process.ProcessName
            WindowTitle = $process.MainWindowTitle
            MainWindowHandle = $process.MainWindowHandle.ToInt64()
        }
    }
}

function Get-TargetWindow {
    $windows = @(Get-ProcessSimulateWindows)
    if ($windows.Count -eq 0) {
        throw '没有找到打开的 Process Simulate 主窗口。请先启动 Process Simulate 并打开工程。'
    }

    $ranked = @($windows | ForEach-Object {
        $score = 0
        if ($_.WindowTitle -match '^\s*Process Simulate') { $score += 100 }
        if ($_.ProcessName -match '^(Tune|Tx|Tecnomatix|Process)') { $score += 50 }
        if ($_.WindowTitle -match '\[[^\]]+\]') { $score += 20 }
        if ($_.ProcessName -match '^(msedge|chrome|firefox|browser)$') { $score -= 100 }

        [pscustomobject]@{
            Score = $score
            Window = $_
        }
    } | Where-Object { $_.Score -gt 0 } | Sort-Object -Property Score -Descending)

    if ($ranked.Count -eq 0) {
        throw '没有找到打开的 Process Simulate 主窗口。请先启动 Process Simulate 并打开工程。'
    }

    $ranked[0].Window
}

function Get-ProjectInfo {
    $window = Get-TargetWindow
    $title = [string]$window.WindowTitle
    $projectName = $null
    $version = $null

    if ($title -match '\[(?<project>[^\]]+)\]') {
        $projectName = $Matches.project
    }

    if ($title -match 'Process Simulate\s+(?<version>[0-9]+(?:\.[0-9]+)*)') {
        $version = $Matches.version
    }

    [pscustomobject]@{
        Found = $true
        Application = 'Process Simulate'
        Version = $version
        ProjectName = $projectName
        WindowTitle = $title
        ProcessId = $window.ProcessId
        ProcessName = $window.ProcessName
        MainWindowHandle = $window.MainWindowHandle
    }
}

function Focus-Window {
    param([Parameter(Mandatory = $true)]$Window)

    $handle = [IntPtr]::new([int64]$Window.MainWindowHandle)
    [Win32WindowTools]::ShowWindow($handle, 9) | Out-Null
    Start-Sleep -Milliseconds 150
    [Win32WindowTools]::SetForegroundWindow($handle) | Out-Null
    Start-Sleep -Milliseconds 150
}

function Save-WindowScreenshot {
    param(
        [Parameter(Mandatory = $true)]$Window,
        [string]$Path
    )

    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.Windows.Forms

    $rect = New-Object Win32WindowTools+RECT
    $handle = [IntPtr]::new([int64]$Window.MainWindowHandle)
    if (-not [Win32WindowTools]::GetWindowRect($handle, [ref]$rect)) {
        throw '无法读取 Process Simulate 窗口位置。'
    }

    $width = $rect.Right - $rect.Left
    $height = $rect.Bottom - $rect.Top
    if ($width -le 0 -or $height -le 0) {
        throw 'Process Simulate 窗口尺寸无效，可能已最小化。'
    }

    if ([string]::IsNullOrWhiteSpace($Path)) {
        $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
        $Path = Join-Path $env:TEMP "process_simulate_$timestamp.png"
    }

    $fullPath = [System.IO.Path]::GetFullPath($Path)
    $directory = [System.IO.Path]::GetDirectoryName($fullPath)
    if (-not [System.IO.Directory]::Exists($directory)) {
        [System.IO.Directory]::CreateDirectory($directory) | Out-Null
    }

    $bitmap = New-Object System.Drawing.Bitmap($width, $height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $bitmap.Size)
        $bitmap.Save($fullPath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }

    [pscustomobject]@{
        Path = $fullPath
        Width = $width
        Height = $height
        WindowTitle = $Window.WindowTitle
    }
}

function Convert-Rect {
    param($Rect)

    if ($null -eq $Rect) {
        return $null
    }

    [pscustomobject]@{
        Left = [int]$Rect.Left
        Top = [int]$Rect.Top
        Width = [int]$Rect.Width
        Height = [int]$Rect.Height
    }
}

function Convert-AutomationElement {
    param(
        [Parameter(Mandatory = $true)]$Element,
        [int]$CurrentDepth,
        [int]$MaxDepth
    )

    $children = @()
    if ($CurrentDepth -lt $MaxDepth) {
        $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
        $child = $walker.GetFirstChild($Element)
        while ($null -ne $child) {
            $children += Convert-AutomationElement -Element $child -CurrentDepth ($CurrentDepth + 1) -MaxDepth $MaxDepth
            $child = $walker.GetNextSibling($child)
        }
    }

    [pscustomobject]@{
        Name = $Element.Current.Name
        AutomationId = $Element.Current.AutomationId
        ClassName = $Element.Current.ClassName
        ControlType = $Element.Current.ControlType.ProgrammaticName
        IsEnabled = $Element.Current.IsEnabled
        IsOffscreen = $Element.Current.IsOffscreen
        BoundingRectangle = Convert-Rect $Element.Current.BoundingRectangle
        Children = $children
    }
}

function Export-UiTree {
    param(
        [Parameter(Mandatory = $true)]$Window,
        [int]$MaxDepth,
        [string]$Path
    )

    Add-Type -AssemblyName UIAutomationClient
    Add-Type -AssemblyName UIAutomationTypes

    $handle = [IntPtr]::new([int64]$Window.MainWindowHandle)
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($handle)
    if ($null -eq $root) {
        throw '无法读取 Process Simulate UI Automation 根节点。'
    }

    $tree = Convert-AutomationElement -Element $root -CurrentDepth 1 -MaxDepth $MaxDepth

    if (-not [string]::IsNullOrWhiteSpace($Path)) {
        $fullPath = [System.IO.Path]::GetFullPath($Path)
        $directory = [System.IO.Path]::GetDirectoryName($fullPath)
        if (-not [System.IO.Directory]::Exists($directory)) {
            [System.IO.Directory]::CreateDirectory($directory) | Out-Null
        }
        $tree | ConvertTo-Json -Depth 32 | Set-Content -LiteralPath $fullPath -Encoding UTF8
        return [pscustomobject]@{
            Path = $fullPath
            Depth = $MaxDepth
            WindowTitle = $Window.WindowTitle
        }
    }

    $tree
}

switch ($Action) {
    'list-windows' {
        ConvertTo-Output @(Get-ProcessSimulateWindows)
    }
    'info' {
        ConvertTo-Output (Get-ProjectInfo)
    }
    'focus' {
        $window = Get-TargetWindow
        Focus-Window -Window $window
        ConvertTo-Output ([pscustomobject]@{
            Focused = $true
            WindowTitle = $window.WindowTitle
            ProcessId = $window.ProcessId
        })
    }
    'screenshot' {
        $window = Get-TargetWindow
        Focus-Window -Window $window
        ConvertTo-Output (Save-WindowScreenshot -Window $window -Path $OutputPath)
    }
    'ui-tree' {
        $window = Get-TargetWindow
        ConvertTo-Output (Export-UiTree -Window $window -MaxDepth $Depth -Path $OutputPath)
    }
    'send-keys' {
        if ([string]::IsNullOrWhiteSpace($Keys)) {
            throw '使用 send-keys 时必须提供 -Keys，例如 -Keys "^f"。'
        }
        Add-Type -AssemblyName System.Windows.Forms
        $window = Get-TargetWindow
        Focus-Window -Window $window
        [System.Windows.Forms.SendKeys]::SendWait($Keys)
        ConvertTo-Output ([pscustomobject]@{
            Sent = $true
            Keys = $Keys
            WindowTitle = $window.WindowTitle
            ProcessId = $window.ProcessId
        })
    }
}


