# Operation Contract

## 请求结构

```json
{
  "schema": "autocad.operation.v1",
  "operationId": "draw-rectangle-001",
  "capability": "primitive.create",
  "input": {
    "primitiveType": "Rectangle",
    "basePoint": [0, 0, 0],
    "width": 100,
    "height": 80,
    "layer": "WALL",
    "colorIndex": 1
  }
}
```

## document.create

用于只创建一张新的 AutoCAD 图纸，不绘制任何对象。传入 `-OutputPath` 时会保存为指定 DWG。

```json
{
  "schema": "autocad.operation.v1",
  "operationId": "create-empty-drawing-001",
  "capability": "document.create"
}
```

`document.create` 不要求 `input` 字段。真实运行时会强制新建图纸，不复用当前活动图纸。

## document.open

用于打开已有 DWG，并激活为当前 AutoCAD 文档。

```json
{
  "schema": "autocad.operation.v1",
  "operationId": "open-drawing-001",
  "capability": "document.open",
  "input": {
    "path": "A:\\demo\\existing.dwg"
  }
}
```

`input.path` 必须指向本机已存在的 DWG 文件。若同一路径的图纸已经打开，后端会复用并激活该文档；否则调用 AutoCAD COM 的 `Documents.Open(path)` 打开。

## primitive.create

公共字段：

- `primitiveType`：`Line`、`Rectangle`、`Circle`、`Text`。
- `basePoint`：三维坐标 `[x, y, z]`。
- `layer`：可选，缺失时使用当前图层。
- `colorIndex`：可选，AutoCAD ACI 色号。

类型字段：

- `Line`：`length`、`endPoint` 或 `delta` 三选一；`length` 表示从 `basePoint` 向 X 正方向画水平线，`endPoint` 是绝对终点 `[x, y, z]`，`delta` 是相对位移 `[dx, dy, dz]`。
- `Rectangle`：`width`、`height`。
- `Circle`：`radius` 或 `diameter`。
- `Text`：`textContent`、`textHeight`。

## 约束

- 数值字段必须是数字且大于 0。
- `basePoint` 必须包含 3 个数字。
- `Line.endPoint` 和 `Line.delta` 必须包含 3 个数字。
- `primitiveType` 必须在支持列表内。
- `capability` 支持 `document.create`、`document.open`、`primitive.create` 和 `primitive.batch`。

## Line 示例

水平线：

```json
{
  "primitiveType": "Line",
  "basePoint": [0, 0, 0],
  "length": 100
}
```

绝对终点线段：

```json
{
  "primitiveType": "Line",
  "basePoint": [0, 0, 0],
  "endPoint": [30, 20, 0]
}
```

相对位移线段：

```json
{
  "primitiveType": "Line",
  "basePoint": [0, 0, 0],
  "delta": [0, 40, 0]
}
```

## primitive.batch

复杂图形优先使用批量契约，确保所有图元在同一个 AutoCAD COM 会话和同一张活动图纸中完成：

```json
{
  "schema": "autocad.operation.v1",
  "operationId": "draw-panel-001",
  "capability": "primitive.batch",
  "input": {
    "operations": [
      {
        "operationId": "outer-frame",
        "primitiveType": "Rectangle",
        "basePoint": [0, 0, 0],
        "width": 260,
        "height": 160,
        "layer": "PANEL_FRAME",
        "colorIndex": 7
      },
      {
        "operationId": "title",
        "primitiveType": "Text",
        "basePoint": [40, 135, 0],
        "textContent": "COM VERIFIED PANEL",
        "textHeight": 7,
        "layer": "PANEL_TEXT",
        "colorIndex": 7
      }
    ]
  }
}
```

`input.operations[]` 的每一项使用 `primitive.create` 的 `input` 字段结构；`operationId` 可选，但建议为每个子图元提供，便于定位失败或核对截图。
