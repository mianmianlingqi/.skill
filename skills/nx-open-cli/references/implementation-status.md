# Implementation Status

## 已实现

- `check-prereqs.ps1`
- `build-reader.ps1`
- `run-reader.ps1`
- `run-nxopen-journal.ps1`
- `Invoke-NxStepToJt.ps1`
- `ExportJt.vb`
- `doctor`
- `session info`
- `component list`
- `component pose`
- `part open` 的结构化路径校验
- `component move` 的结构化参数校验
- 统一 JSON 结果模型
- 真实 `NX Open` 会话连接
- 真实 `doctor`
- 真实 `session info`
- 真实 `part open --apply`
- 真实 `component move --apply` 通道
- `STEP / PRT -> JT` 转换链路

## 未实现

- 真实组件固定
- 更复杂的装配树查询与筛选
- 更稳定的组件定位策略（当前主要按 `Name/DisplayName` 精确匹配）
- 附着用户当前桌面 NX 交互会话

## 当前结论

它现在已经不是纯骨架了，
而是一个“统一收口 NX Open C# CLI 与 NX CAD 转换脚本的 NX 主 skill”。

长期演进路线已经固化到：

- [architecture-roadmap.md](architecture-roadmap.md)

但它仍然只是第一阶段：

- 已经打通真实会话连接
- 已经能列组件、读组件位姿
- 已经打通真实组件移动通道，但仍建议先用安全装配样例复核
- 已经覆盖 `STEP / PRT -> JT`
- 还没有覆盖固定组件和更复杂的装配编辑
- 还没有附着到用户桌面上当前那一份交互 NX 会话
