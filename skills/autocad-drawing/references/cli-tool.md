# CLI Tool

## 目的

`scripts/invoke_autocad_skill.ps1` 是本 skill 的正式后端入口。Codex 通过它连接 AutoCAD COM/ActiveX，完成校验、绘图和保存。

## 常用命令

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\operation.json -DryRun -Pretty
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\operation.json -OutputPath A:\demo\output.dwg -Pretty
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\operation.json -OutputPath A:\demo\output.dwg -NewDocument -Pretty
```

只创建新图纸时，使用 `document.create` operation：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\create-drawing.json -OutputPath A:\demo\empty.dwg -Pretty
```

打开已有图纸时，使用 `document.open` operation：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\open-drawing.json -Pretty
```

## 输出

CLI 默认输出 JSON，方便 Codex 读取：

```json
{
  "Status": "Success",
  "ExitCode": 0,
  "Stage": "completed",
  "OperationId": "draw-rectangle-001",
  "CreatedCount": 1,
  "CreatedObjects": [
    {
      "Type": "AcDbPolyline",
      "Layer": "WALL",
      "Note": "rectangle polyline"
    }
  ],
  "OutputPath": "A:\\demo\\output.dwg"
}
```

## 推荐调用顺序

新建绘图：

```text
DryRun -> real run with OutputPath
```

新建空白图纸：

```text
document.create DryRun -> document.create real run with OutputPath
```

打开已有图纸：

```text
document.open DryRun -> document.open real run
```

正式绘图前先 DryRun。DryRun 只校验 operation 并返回计划，不连接 AutoCAD，也不会修改图纸：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\35928\.codex\skills\autocad-drawing\scripts\invoke_autocad_skill.ps1 -OperationPath A:\demo\operation.json -DryRun -Pretty
```

如果真实运行失败，优先查看 `Stage` 和 `ErrorMessage`：`validate` 表示 operation 输入错误，`connect` 表示 AutoCAD COM 会话不可用，`draw` 表示对象创建失败，`save` 表示保存失败。

真实绘图成功后必须截图验证 AutoCAD 画面，截图路径和视觉结论要随交付一起说明。

复杂图形优先生成 `primitive.batch` operation，避免多个 CLI 调用在多文档 AutoCAD 环境中落到不同活动图纸。

测试图或新图优先使用 `-NewDocument` 强制新建干净图纸；只有明确要改当前图纸时才省略它。

`scripts/autocad_cli.py` 是旧辅助入口，只在需要兼容历史命令时使用。
