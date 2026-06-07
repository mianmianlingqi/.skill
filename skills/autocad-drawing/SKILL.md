---
name: autocad-drawing
description: Control AutoCAD directly through a local PowerShell COM/ActiveX CLI backend. Use when Codex needs to create, save, inspect, or draw in AutoCAD from operation JSON, including lines, rectangles, circles, text, layers, colors, and simple CAD automation through scripts/invoke_autocad_skill.ps1.
---

# AutoCAD Drawing

## 核心定位

使用本 skill 通过 **PowerShell Direct COM/ActiveX** 直接操纵本机 AutoCAD。正式后端是 `scripts/invoke_autocad_skill.ps1`，Codex 生成 operation JSON，然后调用 PowerShell CLI 连接正在运行的 AutoCAD 或新建图纸并绘制。

不要再把 AutoCAD .NET API 或 Python COM CLI 作为默认后端。除非用户明确要求插件开发或兼容旧入口，否则优先使用 PowerShell COM CLI 完成绘图、新建、保存和基础对象操作。

## 工作流

1. 先确认用户要新建空白图纸、打开已有图纸，还是绘制图形；绘图时确认单位、基准点、尺寸、图层和输出文件。
2. 将最终绘图动作表达为最小 operation JSON；格式见 `references/operation-contract.md`。
3. 先运行 `scripts/invoke_autocad_skill.ps1 -OperationPath <json> -DryRun -Pretty` 做本地契约校验。
4. 新建空白图纸使用 `document.create`；打开已有图纸使用 `document.open`；绘图使用 `primitive.create` 或 `primitive.batch`。
5. 运行 `scripts/invoke_autocad_skill.ps1 -OperationPath <json> -OutputPath <dwg> -Pretty` 通过 AutoCAD COM 对象模型执行并保存；复杂图或测试图优先加 `-NewDocument`。
6. 绘制完成后必须截图验证 AutoCAD 画面；优先保存截图到任务输出目录或临时目录。
7. 交付时说明创建/绘制对象、保存路径、截图路径和验证结果。

## CLI 命令

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -DryRun -Pretty
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -OutputPath path/to/output.dwg -Pretty
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -OutputPath path/to/output.dwg -NewDocument -Pretty
```

PowerShell CLI 会自动获取或创建 `AutoCAD.Application` COM 会话，自动关闭已知的 `AutoCAD - DWG 关联` 阻塞弹窗，并通过 `ModelSpace.AddLine/AddLightWeightPolyline/AddCircle/AddText` 直绘。`scripts/autocad_cli.py` 仅作为旧辅助入口保留，不作为默认路径。

每次真实绘图后都运行桌面截图验证。Windows 上可使用 `screenshot` skill 的 `scripts/take_screenshot.ps1 -ActiveWindow`，截图后必须实际查看图片，确认 AutoCAD 中能看到新增对象、视图没有空白、保存路径正确。

## 已知洞察

- PowerShell COM 调用 AutoCAD 时，点数组和数组嵌套的封送很脆弱。`AddLightWeightPolyline` 这类需要扁平点数组的接口可能返回成功，但实际几何会错误连线。
- 不要用“CLI 成功、对象数量正确、截图非空”作为充分验收条件。必须检查截图里的几何形状：矩形应水平/垂直闭合，圆应位于预期位置，文字不应被斜线穿透。
- 矩形默认用 4 条 `AddLine` 创建，这是当前 PowerShell COM 后端的保守正确路径。只有重新做过截图验收和几何核对后，才允许引入 `AddLightWeightPolyline` 优化。
- 从 PDF/网页参考图绘制时，先提取并写明关键尺寸，再绘图；如果 PDF 直链被 Cloudflare 或脚本拦截，优先使用浏览器可见内容、搜索摘要或备用公开资料交叉确认尺寸，并在交付中说明来源限制。
- 截图验收前必须确认活动窗口标题是目标 DWG，不是浏览器 PDF、旧 DWG 标签或 AutoCAD 修复面板占据的错误画面。截图失败时先激活 AutoCAD 目标文档、隐藏修复面板，再重新截图。
- 不要把 `PDFIMPORT` 的结果称为“完整可正常编辑图纸”。PDF 导入通常会产生大量碎线、碎多段线、独立文字和填充碎片，视觉上接近但缺少 CAD 语义，不适合作为正式工程图交付。
- 不要把凭截图和少量尺寸手工重画的结果称为“完整临摹”。如果没有逐项校核所有轮廓、圆角、孔位、剖面、标注、标题栏和技术要求，只能称为草图或阶段稿。
- 用户要求“每根线、每个标注都可正常编辑”时，必须采用分阶段语义重建：先保留 PDF Underlay 作为只读参考，再逐视图提取尺寸清单，逐层重建几何、中心线、剖面、文字和真实 Dimension，最后用截图叠对和对象类型检查验收。
- “不丢失任何细节”和“全部变成 CAD 语义对象”不能一次自动保证。前者使用 PDF Underlay 最可靠；后者需要工程图重建和人工/模型逐项校核，必须在交付中明确边界。

## PDF 到 CAD 绘制流程

1. 先保存参考链接和本地输出目录；能下载 PDF 就下载并渲染页面，不能下载时说明拦截原因。
2. 如果用户要求不丢细节，先创建 PDF Underlay 版本作为基准，不要直接承诺可编辑语义图纸。
3. 如果用户要求正式可编辑图纸，先建立尺寸清单和图层规范，再分视图重建；每完成一个视图都截图和对象类型检查。
4. 抽取关键尺寸并写入 operation 生成脚本或交付说明，避免凭视觉比例乱画。
5. 对工程图示意优先使用可靠图元：圆、圆弧、直线、真实 Dimension、Text/MText、Hatch。暂不把 `PDFIMPORT` 结果作为正式对象来源。
6. 绘制后先用 COM 检查目标 DWG 的对象数量、对象类型和图层分布，再截图核对几何形状与尺寸文字。
7. 交付时必须标注结果等级：`PDF底图保真版`、`PDF碎片导入参考版`、`语义重建阶段稿` 或 `已逐项校核正式版`。只有逐项校核后的结果才能称为正式版。

## 支持能力

第一版正式支持：

- `document.create`：创建新 AutoCAD 图纸，可通过 `-OutputPath` 保存为 DWG。
- `document.open`：打开已有 DWG，并激活为当前 AutoCAD 文档。
- `primitive.create`：创建 `Line`、`Rectangle`、`Circle`、`Text`；`Line` 支持水平 `length`、绝对 `endPoint` 或相对 `delta`。
- `primitive.batch`：在一次 COM 会话中顺序创建多个基础图元，复杂图形优先使用它。
- 图层：`input.layer` 自动创建并赋给对象。
- 颜色：`input.colorIndex` 可设置 AutoCAD ACI 色号。
- 保存：保存当前活动图纸或另存为指定路径。

后续可扩展：

- 多段线、圆弧、标注、块参照、填充、表格。
- 当前选区读取和对象属性修改。
- 批量 operation 文件。

## 安全边界

- 不执行任意脚本。
- 不默认执行删除、炸开、清理、跨图纸批量替换。
- 不在未确认当前图纸时修改用户重要文件。
- 复杂或高风险操作先新建测试图纸验证。
- COM 后端没有强事务，执行失败后需要用 AutoCAD Undo 或另存副本规避风险。

## 参考资料

- CLI 使用：`references/cli-tool.md`
- COM 后端：`references/com-backend.md`
- operation 契约：`references/operation-contract.md`
- 执行与验证：`references/execution-and-verification.md`
