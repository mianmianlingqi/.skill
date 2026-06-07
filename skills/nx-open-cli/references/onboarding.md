# Onboarding

第一次在一台机器上启用统一 `NX` 主 skill 时，按下面顺序确认：

1. 本机能找到 `NX` 安装根目录。
2. `NXBIN\ugraf.exe` 存在。
3. skill 目录下 `assets\nx-open-cli\src\NxOpenCli\NxOpenCli.csproj` 存在。
4. `scripts\check-prereqs.ps1` 可以通过。
5. `scripts\build-reader.ps1` 可以完成构建。
6. `scripts\run-reader.ps1 -CliArgs "--json","doctor"` 可以正常输出 JSON。

如果用户报告“找不到 NX / 不能运行 / CLI 不存在 / 构建失败”，优先让用户执行：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\check-prereqs.ps1"
```
