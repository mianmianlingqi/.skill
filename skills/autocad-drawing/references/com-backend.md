# COM Backend

## 后端选择

本 skill 使用 AutoCAD COM/ActiveX 作为正式绘图后端。`scripts/invoke_autocad_skill.ps1` 通过 PowerShell 获取 `AutoCAD.Application`，然后使用 `ActiveDocument.ModelSpace` 的 COM 方法创建对象。

## 绘图 API

- 直线：`ModelSpace.AddLine(startPoint, endPoint)`
- 圆：`ModelSpace.AddCircle(centerPoint, radius)`
- 文字：`ModelSpace.AddText(text, insertionPoint, height)`
- 矩形：默认用 4 条 `ModelSpace.AddLine(startPoint, endPoint)` 创建，避免 PowerShell COM 对 LWPOLYLINE 点数组封送造成错误连线。
- 图层：`Document.Layers.Add(name)`，再设置 `entity.Layer = name`
- 颜色：`entity.Color = colorIndex`
- 保存：`Document.Save()` 或 `Document.SaveAs(path)`

## 根因洞察

上一次复杂面板图出现严重斜线和三角形，并不是 AutoCAD 画布或截图问题，而是后端几何创建方式有缺陷：PowerShell COM 将点数组传给 `AddLightWeightPolyline(points)` 时，调用可能返回成功，但 AutoCAD 收到的点序列并不可靠，最终把矩形顶点错误连接成斜线。

这类问题的危险点在于：COM 返回成功、DWG 能保存、对象数量也正确，但几何已经错了。因此本 skill 对 PowerShell COM 后端采用以下约束：

- 对矩形等基础闭合轮廓，默认使用显式 `AddLine` 分段创建，不依赖 LWPOLYLINE 点数组封送。
- 避免把点数组放进嵌套 PowerShell 数组后再传给 COM；需要传点时先保存到明确变量，再作为单个参数传入。
- 引入新的 COM 几何 API 时，必须用截图核对几何形状，不能只看返回状态和对象数量。
- `AddLightWeightPolyline` 暂不作为矩形默认实现；若以后恢复，必须增加专门 smoke test 和截图验收。

## 运行前提

- Windows 环境。
- 本机已安装 AutoCAD。
- AutoCAD 已启动时会优先复用当前实例；未启动时 CLI 会尝试创建 `AutoCAD.Application`。
- 当前用户有权限通过 COM 访问 AutoCAD。
- 若出现 `AutoCAD - DWG 关联` 阻塞弹窗，CLI 会尝试自动关闭后再获取活动文档。
- AutoCAD 短暂繁忙导致 `RPC_E_CALL_REJECTED` 时，CLI 会对关键 COM 调用进行有限重试。

## 风险

COM 直接操作当前活动图纸，没有 AutoCAD .NET API 插件那样的强事务边界。对重要 DWG 操作前，优先另存副本或新建测试图纸。

## 不做的事

- 不把 COM 封装成任意命令执行器。
- 不默认使用 `SendCommand` 绘图。
- 不默认删除、炸开、清理或批量替换对象。
