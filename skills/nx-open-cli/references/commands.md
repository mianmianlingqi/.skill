# Commands

当前统一 NX 工作台 skill 支持这些核心命令：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","doctor"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","session","info"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","part","open","A:\project\demo\model.prt"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","list","--project","A:\project\demo\assy.prt","--contains","tray","--limit","50"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","pose","Tray_00","--project","A:\project\demo\assy.prt"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","move","model2","--project","A:\project\demo\assy.prt","--dx","10","--dy","0","--dz","-5"
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\Invoke-NxStepToJt.ps1" -InputPath "A:\project\demo\model.step" -OutputPath "A:\project\demo\model.jt"
```

说明：

- 默认走 dry-run 语义。
- 只有显式传入 `--apply` 才表示请求真实执行。
- `doctor` 与 `session info` 已优先走真实 `NX Open journal`。
- `component list` 与 `component pose` 已优先走真实 `NX Open journal`。
- `part open --apply` 与 `component move --apply` 已优先走真实 `run_journal + NX Open C#` 通道。
- `STEP / PRT -> JT` 已统一收口到 `Invoke-NxStepToJt.ps1`。
- 其中 `doctor`、`session info` 已完成真实链路验证。
- `component move --apply` 当前已接通真实通道，但仍建议先在安全装配样例中复核移动效果。
- 当前真实通道默认启动独立 `NX` 会话，不等于已经附着用户桌面上当前那一份交互 `NX`。
- 其余命令仍可能停留在 CLI 骨架或 dry-run 阶段。
