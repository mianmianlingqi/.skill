function Use-CodexUtf8Terminal {
    [CmdletBinding()]
    param()

    [Console]::InputEncoding = [System.Text.Encoding]::UTF8
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $script:OutputEncoding = [System.Text.UTF8Encoding]::new($false)

    try {
        chcp 65001 > $null
    }
    catch {
        Write-Warning "无法切换代码页到 UTF-8：$($_.Exception.Message)"
    }
}

Use-CodexUtf8Terminal
