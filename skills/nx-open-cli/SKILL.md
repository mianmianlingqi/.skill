---
name: nx-open-cli
description: Use when Codex needs one unified Siemens NX skill for local NX Open C# CLI automation, STEP/STP to PRT/JT conversion, component listing, component pose reading, component move planning or execution, session inspection, or NX environment diagnostics on this Windows machine.
---

# Unified NX Workbench

## Overview

这个 skill 现在是本机唯一的 `NX` 主 skill，统一收口了两类能力：

1. `NX Open C# CLI`
2. `STEP / STP -> PRT -> JT` 转换脚本

它适合做三类事情：

- 检查本机 `NX` 环境是否可用
- 读取或操作装配里的组件
- 把 `STEP / PRT` 转成给 `Process Simulate` 用的 `JT`

## Architecture Baseline

后续所有开发默认遵循统一架构路线：

- 只做后台对象控制，不做 `UI` 自动化
- 命令按对象域扩展，不按零散页面扩展
- 目标是支撑上千种命令，而不是继续堆 `switch`
- 新命令优先落到统一命令平台，不新增平行脚本体系

架构总说明见：

- [references/architecture-roadmap.md](references/architecture-roadmap.md)

如果用户要继续开发这个 skill，先按该文档判断：

1. 新需求属于哪个命令域
2. 是否应落到共享命令注册表
3. 应走 `dry-run`、`journal` 还是 `translation` 执行链
4. 是否需要先补共享应用服务层，而不是直接补一个临时命令

## When To Use

当用户有下面这些需求时使用这个 skill：

- 检查本机 `NX` 是否安装正确、版本路径是否可用
- 读取当前机器的 `NX` 会话或指定 `PRT` 装配信息
- 输出装配组件清单
- 读取某个组件的实时或指定装配位姿
- 规划或执行组件移动
- 把 `STEP / STP` 导入 `NX` 并导出 `JT`
- 诊断 `NX Open` 自动化是否可行

## First Priority

第一次在一台机器上使用这个 skill，或者用户明确说“链路不可用 / 找不到 NX / 无法打开模型 / 没装环境 / 不知道 API 能不能用”时，必须先做可用化预检，不要直接执行业务命令。

优先执行：

- `scripts/check-prereqs.ps1`
- 必要时带 `-ProjectPath`
- 非默认安装路径时带 `-NxRoot`

详细引导看：

- [references/onboarding.md](references/onboarding.md)
- [references/commands.md](references/commands.md)

## Workflow

### 1. 先做可用化预检

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\check-prereqs.ps1"
```

如果已经知道目标模型路径，建议运行：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\check-prereqs.ps1" -ProjectPath "A:\project\demo\assy.prt"
```

### 2. 走统一 CLI

只要是下面这些动作，优先走 `run-reader.ps1`：

- `doctor`
- `session info`
- `component list`
- `component pose`
- `component move`
- `part open`

如果命令属于真实 `NX Open` 读取或写入通道，`run-reader.ps1` 会自动切到 `run_journal.exe + C# journal`。

### 3. 转换 JT 走统一脚本

如果目标是 `STEP / PRT -> JT`，优先运行：

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\Invoke-NxStepToJt.ps1" -InputPath "A:\project\demo\model.step" -OutputPath "A:\project\demo\model.jt"
```

这条链路已经合并到本 skill，不再需要单独的 `nx-cad-control`。

### 4. 先只读，再写入

推荐顺序：

1. 先跑 `doctor / session info`
2. 再做 `component list / component pose`
3. 最后才做 `component move --apply`
4. 涉及导出时，再跑 `Invoke-NxStepToJt.ps1`

### 5. 后续扩展遵循对象域

后续优先按这些命令域扩展：

- `session.*`
- `part.*`
- `component.*`
- `gantt.*`
- `joint.*`
- `motor.*`
- `collision.*`
- `sensor.*`
- `logic.*`
- `translation.*`

如果新需求落不到这些域里，先补架构说明，再决定实现方式，不要直接加孤立命令。

## Command Quick Reference

### 环境检查

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","doctor"
```

### 会话信息

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","session","info"
```

### 列组件

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","list","--project","A:\project\demo\assy.prt","--contains","tray","--limit","50"
```

### 读组件位姿

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","pose","Tray_00","--project","A:\project\demo\assy.prt"
```

### 移动组件

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\run-reader.ps1" -CliArgs "--json","component","move","Tray_00","--project","A:\project\demo\assy.prt","--dx","10","--dy","0","--dz","-5","--apply"
```

### STEP 转 JT

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.codex\skills\nx-open-cli\scripts\Invoke-NxStepToJt.ps1" -InputPath "A:\project\demo\model.step" -OutputPath "A:\project\demo\model.jt"
```

## Current Capability Boundary

当前内部 CLI 已实现：

- 检查本机 `NX` 安装目录
- 检查常见 `NX` 进程状态
- 输出统一 JSON 结果
- 真实 `doctor`
- 真实 `session info`
- 真实 `part open --apply`
- 真实 `component move --apply`
- 真实 `component list`
- 真实 `component pose`

当前转换链路已实现：

- `STEP / STP -> PRT`
- `PRT -> JT`
- `STEP / PRT -> JT`
- `per-part / monolithic / mimic / fullshatter` 结构切换

## Safety And Accuracy

- 默认不要假设已经附着到用户桌面上当前交互中的那一窗 `NX`
- 读取位姿时，要区分“组件原点位姿”和“夹爪末端点位姿”
- 写入操作前优先建议用户保存副本或单独备份
- 遇到 `JT` 轻量体、收敛体、未完全加载组件时，不要擅自承诺精确编辑能力
- `STEP -> JT` 解决的是转换与轻量化，不会自动修复源模型破面或错位

## References

- [references/architecture-roadmap.md](references/architecture-roadmap.md)
- [references/onboarding.md](references/onboarding.md)
- [references/commands.md](references/commands.md)
- [references/implementation-status.md](references/implementation-status.md)
- [references/nxopen-capabilities.md](references/nxopen-capabilities.md)
- [references/nx-translation-notes.md](references/nx-translation-notes.md)
