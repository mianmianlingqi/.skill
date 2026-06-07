# Execution And Verification

## 校验

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -DryRun -Pretty
```

## 连接 AutoCAD

真实运行时自动连接或创建 `AutoCAD.Application` COM 会话。若 AutoCAD 有已知 DWG 关联弹窗，CLI 会尝试自动关闭。

## 绘图

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -OutputPath A:\demo\output.dwg -Pretty
```

绘图成功后，CLI 会返回 `Status: Success`、对象类型、图层、文档名和路径。

## 新建图纸

创建空白图纸使用 `document.create` operation：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath create-drawing.json -OutputPath A:\demo\empty.dwg -Pretty
```

新建图纸成功后，CLI 会返回 `Status: Success`、`CreatedCount: 0` 和保存路径。

## 打开图纸

打开已有 DWG 使用 `document.open` operation：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath open-drawing.json -Pretty
```

打开成功后，CLI 会返回 `Status: Success`、`CreatedCount: 0`、`DocumentName` 和 `DocumentPath`。如果同一路径图纸已经打开，后端会复用并激活它。

复杂图或测试图优先加 `-NewDocument`：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/invoke_autocad_skill.ps1 -OperationPath operation.json -OutputPath A:\demo\output.dwg -NewDocument -Pretty
```

## 保存

传入 `-OutputPath` 时会自动保存为指定 DWG；不传时只修改当前活动图纸。

## 验证标准

- CLI 返回 `Status: Success` 且 `ExitCode: 0`。
- 新建图纸时，AutoCAD 当前文档应切换为新 DWG；打开图纸时，`DocumentPath` 应匹配目标 DWG；绘图时，AutoCAD 中能看到新对象。
- 保存路径存在。
- 每次真实绘图后必须截图并查看截图，确认图形可见、不是空白视图、关键对象位置合理。
- 截图验收必须核对几何形状本身是否正确；只看到对象或对象数量正确不能算通过。
- 几何验收至少检查：矩形没有斜穿线或三角形误连，圆没有明显偏离预期区域，文字没有被非预期线段穿透，复杂图没有落到旧文档标签。
- 重要图纸操作前已有副本或测试图纸。

## 失败复盘规则

如果截图发现几何错误，即使 CLI 返回成功也必须判定为失败。优先排查以下根因：

- PowerShell COM 点数组封送错误，尤其是 `AddLightWeightPolyline`、嵌套数组、隐式数组展开。
- 多文档 AutoCAD 环境中没有使用 `-NewDocument`，导致对象画入旧活动图纸。
- 视图没有激活目标 DWG，截图看到的是旧标签或局部画面。
- 截图抓到了浏览器 PDF、网页或其他前景窗口，而不是 AutoCAD 目标 DWG。
- AutoCAD 左侧修复面板或其他停靠面板占据模型区，导致截图只看到局部图形。
- 新建图纸后立刻绘制时 `ModelSpace` 可能还未初始化完成；后端必须等待非空 `ModelSpace` 后再进入绘图阶段。

修复后必须重新绘图、重新截图，并在交付中说明旧截图为什么失败。

## 截图验证

Windows 上优先截取 AutoCAD 活动窗口：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\screenshot\scripts\take_screenshot.ps1 -Path A:\demo\autocad_verify.png -ActiveWindow
```

截图前可通过 AutoCAD COM 调用 `ZoomExtents()`，确保新图形进入视野。交付时必须报告截图路径；如果截图失败，要说明失败原因，并至少说明 DWG 保存验证和 CLI 返回结果。

截图前检查：

- 使用 AutoCAD 进程窗口标题确认当前窗口包含目标 DWG 文件名。
- 若前景仍是浏览器 PDF，先用 `WScript.Shell.AppActivate(<acad pid>)` 激活 AutoCAD，再截图。
- 若出现“图形修复管理器”等面板遮挡模型区，可发送 `._DRAWINGRECOVERYHIDE` 后再 `._ZOOM _E`。
- 若截图只能看到局部，仍可作为“对象存在”证据，但不能作为完整几何验收；需要继续调整视图或说明限制。

## PDF 参考图绘制

- 优先下载 PDF 并渲染页面；若下载被 Cloudflare、登录、Cookie 或脚本挑战拦截，改用浏览器可见页面、搜索摘要或备用资料交叉确认尺寸。
- 在 operation 或交付说明中记录关键尺寸来源，例如轴承 `d`、`D`、`B`、倒角半径、肩径等。
- 用 `primitive.batch` 一次性绘制参考图，减少多次调用造成的活动文档漂移。
- 绘制后同时检查 COM 对象统计和截图几何；对象数量正确但截图几何错误时判定失败。
