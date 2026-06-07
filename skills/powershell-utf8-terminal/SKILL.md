---
name: powershell-utf8-terminal
description: Windows PowerShell 中文终端兼容规则。Use whenever Codex runs shell or PowerShell commands on Windows, especially with Chinese paths, Chinese filenames, Chinese text files, Markdown, logs, rg output, git output, Get-Content, Set-Content, or any terminal output that may become mojibake. Apply the UTF-8 terminal prelude and prefer literal-path, explicit-encoding commands.
---

# PowerShell UTF-8 Terminal

## 核心规则

在 Windows PowerShell 中执行命令前，先切换到 UTF-8 兼容模式。只要任务涉及中文路径、中文文件名、中文内容、Markdown、日志、`rg`、`git`、`Get-Content`、`Set-Content` 或其他 CLI 输出，就默认使用这套前缀。

标准前缀：

```powershell
[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
chcp 65001 > $null
```

在 Codex 的 `functions.shell_command` 中优先压成单行形式：

```powershell
[Console]::InputEncoding = [System.Text.Encoding]::UTF8; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $OutputEncoding = [System.Text.UTF8Encoding]::new($false); chcp 65001 > $null; <你的命令>
```

## 命令约定

- 读取中文文本：使用 `Get-Content -Raw -Encoding UTF8 -LiteralPath '<路径>'`。
- 写入中文文本：使用 `Set-Content -Encoding UTF8 -LiteralPath '<路径>'`。如果是在代码仓库里手工改文件，仍优先使用 `apply_patch`。
- 访问中文路径：优先使用 `-LiteralPath`，避免通配符和转义误伤。
- 搜索文本：优先使用 `rg`，并在同一条命令前加 UTF-8 前缀。
- 列目录或对象：优先让 PowerShell 直接输出 `Select-Object` 结果，不混用 `cmd /c`。
- 如果显式 `UTF8` 读取后仍乱码，再尝试 `-Encoding Default` 判断文件是否本身就是本地 ANSI 或 GBK 编码。

## 推荐模板

列目录：

```powershell
[Console]::InputEncoding = [System.Text.Encoding]::UTF8; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $OutputEncoding = [System.Text.UTF8Encoding]::new($false); chcp 65001 > $null; Get-ChildItem -Force -LiteralPath 'A:\面面学习档案' | Select-Object Mode,Length,LastWriteTime,Name
```

读取 Markdown：

```powershell
[Console]::InputEncoding = [System.Text.Encoding]::UTF8; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $OutputEncoding = [System.Text.UTF8Encoding]::new($false); chcp 65001 > $null; Get-Content -Raw -Encoding UTF8 -LiteralPath 'A:\面面学习档案\长期总览.md'
```

搜索文本：

```powershell
[Console]::InputEncoding = [System.Text.Encoding]::UTF8; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8; $OutputEncoding = [System.Text.UTF8Encoding]::new($false); chcp 65001 > $null; rg --hidden --glob '!_backup/**' '机械' 'A:\面面学习档案'
```

## 辅助脚本

如果需要在较长的 PowerShell 会话里复用这套设置，可以点源脚本：

```powershell
. 'C:\Users\35928\.codex\skills\powershell-utf8-terminal\scripts\Use-CodexUtf8.ps1'
Use-CodexUtf8Terminal
```

短命令仍优先直接使用单行前缀，这样依赖更少，也更稳定。
