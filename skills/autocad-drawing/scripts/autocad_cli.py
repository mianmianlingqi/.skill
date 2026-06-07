#!/usr/bin/env python3
"""AutoCAD COM 绘图 CLI。"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

import validate_operation


def main() -> int:
    parser = argparse.ArgumentParser(description="AutoCAD COM 绘图 CLI。")
    subparsers = parser.add_subparsers(dest="command", required=True)

    validate_parser = subparsers.add_parser("validate", help="校验 operation JSON。")
    validate_parser.add_argument("operation", type=Path)

    subparsers.add_parser("com-probe", help="探测 AutoCAD COM 实例。")

    new_parser = subparsers.add_parser("com-new", help="新建 AutoCAD 图纸。")
    new_parser.add_argument("--template", default="", help="可选模板文件。")

    open_parser = subparsers.add_parser("com-open", help="打开 DWG 文件。")
    open_parser.add_argument("file", type=Path)

    save_parser = subparsers.add_parser("com-save", help="保存当前图纸。")
    save_parser.add_argument("--file", type=Path, help="另存为路径；缺失时保存当前图纸。")

    run_parser = subparsers.add_parser("com-run", help="通过 COM 对象模型执行 operation。")
    run_parser.add_argument("operation", type=Path)

    command_parser = subparsers.add_parser("to-command", help="生成等价 AutoCAD 命令文本，仅用于调试。")
    command_parser.add_argument("operation", type=Path)

    args = parser.parse_args()

    if args.command == "validate":
        return command_validate(args.operation)
    if args.command == "com-probe":
        return command_com_probe()
    if args.command == "com-new":
        return command_com_new(args.template)
    if args.command == "com-open":
        return command_com_open(args.file)
    if args.command == "com-save":
        return command_com_save(args.file)
    if args.command == "com-run":
        return command_com_run(args.operation)
    if args.command == "to-command":
        return command_to_command(args.operation)

    return fail("UnknownCommand", f"未知命令：{args.command}")


def command_validate(path: Path) -> int:
    errors = validate_operation.validate_file(path)
    if errors:
        return print_json({"success": False, "errorCode": "InvalidOperation", "errors": errors}, exit_code=1)
    return print_json({"success": True, "message": "operation 校验通过。"})


def command_com_probe() -> int:
    script = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$acad = [Runtime.InteropServices.Marshal]::GetActiveObject("AutoCAD.Application")
$doc = $null
try { $doc = $acad.ActiveDocument } catch { }
[pscustomobject]@{
  success = $true
  backend = "com"
  visible = $acad.Visible
  version = $acad.Version
  documentName = $(if ($doc) { $doc.Name } else { $null })
  documentPath = $(if ($doc) { $doc.FullName } else { $null })
  message = "已连接到 AutoCAD COM。"
} | ConvertTo-Json -Compress
"""
    return run_powershell_json(script)


def command_com_new(template: str) -> int:
    script = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$acad = [Runtime.InteropServices.Marshal]::GetActiveObject("AutoCAD.Application")
$acad.Visible = $true
$template = $env:AUTOCAD_CLI_TEMPLATE
if ([string]::IsNullOrWhiteSpace($template)) {
  $doc = $acad.Documents.Add()
} else {
  $doc = $acad.Documents.Add($template)
}
[pscustomobject]@{
  success = $true
  backend = "com"
  documentName = $doc.Name
  documentPath = $doc.FullName
  message = "已新建 AutoCAD 图纸。"
} | ConvertTo-Json -Compress
"""
    env = os.environ.copy()
    env["AUTOCAD_CLI_TEMPLATE"] = template
    return run_powershell_json(script, env=env)


def command_com_open(file_path: Path) -> int:
    if not file_path.exists():
        return fail("FileNotFound", f"DWG 文件不存在：{file_path}")

    script = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$acad = [Runtime.InteropServices.Marshal]::GetActiveObject("AutoCAD.Application")
$acad.Visible = $true
$doc = $acad.Documents.Open($env:AUTOCAD_CLI_FILE)
[pscustomobject]@{
  success = $true
  backend = "com"
  documentName = $doc.Name
  documentPath = $doc.FullName
  message = "已打开 DWG 文件。"
} | ConvertTo-Json -Compress
"""
    env = os.environ.copy()
    env["AUTOCAD_CLI_FILE"] = str(file_path)
    return run_powershell_json(script, env=env)


def command_com_save(file_path: Path | None) -> int:
    script = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$acad = [Runtime.InteropServices.Marshal]::GetActiveObject("AutoCAD.Application")
$doc = $acad.ActiveDocument
$file = $env:AUTOCAD_CLI_FILE
if ([string]::IsNullOrWhiteSpace($file)) {
  $doc.Save()
} else {
  $parent = Split-Path -Parent $file
  if ($parent -and -not (Test-Path -LiteralPath $parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
  }
  $doc.SaveAs($file)
}
[pscustomobject]@{
  success = $true
  backend = "com"
  documentName = $doc.Name
  documentPath = $doc.FullName
  message = "图纸已保存。"
} | ConvertTo-Json -Compress
"""
    env = os.environ.copy()
    env["AUTOCAD_CLI_FILE"] = "" if file_path is None else str(file_path)
    return run_powershell_json(script, env=env)


def command_com_run(path: Path) -> int:
    load_result = load_valid_operation(path)
    if not load_result["success"]:
        return print_json(load_result, exit_code=1)

    operation = load_result["operation"]
    input_data = operation["input"]
    script = build_com_script(input_data)

    env = os.environ.copy()
    env["AUTOCAD_CLI_INPUT"] = json.dumps(input_data, ensure_ascii=False)
    return run_powershell_json(script, env=env)


def command_to_command(path: Path) -> int:
    load_result = load_valid_operation(path)
    if not load_result["success"]:
        return print_json(load_result, exit_code=1)

    try:
        command = build_command_text(load_result["operation"]["input"])
    except ValueError as exc:
        return fail("BuildCommandFailed", str(exc))
    return print_json({"success": True, "command": command})


def load_valid_operation(path: Path) -> dict[str, Any]:
    errors = validate_operation.validate_file(path)
    if errors:
        return {"success": False, "errorCode": "InvalidOperation", "errors": errors}
    return {"success": True, "operation": json.loads(path.read_text(encoding="utf-8-sig"))}


def build_com_script(input_data: dict[str, Any]) -> str:
    primitive_type = input_data["primitiveType"]
    if primitive_type == "Line":
        method = "AddLine"
    elif primitive_type == "Rectangle":
        method = "AddRectangle"
    elif primitive_type == "Circle":
        method = "AddCircle"
    elif primitive_type == "Text":
        method = "AddText"
    else:
        raise ValueError(f"不支持的 primitiveType：{primitive_type}")

    return rf"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$inputData = $env:AUTOCAD_CLI_INPUT | ConvertFrom-Json
$acad = [Runtime.InteropServices.Marshal]::GetActiveObject("AutoCAD.Application")
$acad.Visible = $true
$doc = $acad.ActiveDocument
if ($null -eq $doc) {{ throw "当前没有活动图纸，请先运行 com-new 或 com-open。" }}
$model = $doc.ModelSpace

function Ensure-Layer($document, [string]$name) {{
  if ([string]::IsNullOrWhiteSpace($name)) {{ return $null }}
  try {{
    return $document.Layers.Item($name)
  }} catch {{
    return $document.Layers.Add($name)
  }}
}}

function Apply-Common($entity, $inputData) {{
  if ($inputData.PSObject.Properties.Name -contains "layer" -and -not [string]::IsNullOrWhiteSpace([string]$inputData.layer)) {{
    Ensure-Layer $doc ([string]$inputData.layer) | Out-Null
    $entity.Layer = [string]$inputData.layer
  }}
  if ($inputData.PSObject.Properties.Name -contains "colorIndex") {{
    $entity.Color = [int]$inputData.colorIndex
  }}
  try {{ $entity.Update() }} catch {{ }}
}}

$base = $inputData.basePoint
$x = [double]$base[0]
$y = [double]$base[1]
$z = [double]$base[2]
$created = $null
$displayName = $inputData.primitiveType

switch ("{method}") {{
  "AddLine" {{
    $length = [double]$inputData.length
    [double[]]$start = @($x, $y, $z)
    [double[]]$end = @($x + $length, $y, $z)
    $created = $model.AddLine($start, $end)
    $displayName = "直线"
  }}
  "AddRectangle" {{
    $width = [double]$inputData.width
    $height = [double]$inputData.height
    [double[]]$points = @($x, $y, $x + $width, $y, $x + $width, $y + $height, $x, $y + $height)
    $created = $model.AddLightWeightPolyline($points)
    $created.Closed = $true
    $displayName = "矩形"
  }}
  "AddCircle" {{
    if ($inputData.PSObject.Properties.Name -contains "radius") {{
      $radius = [double]$inputData.radius
    }} else {{
      $radius = [double]$inputData.diameter / 2.0
    }}
    [double[]]$center = @($x, $y, $z)
    $created = $model.AddCircle($center, $radius)
    $displayName = "圆"
  }}
  "AddText" {{
    [double[]]$insert = @($x, $y, $z)
    $created = $model.AddText([string]$inputData.textContent, $insert, [double]$inputData.textHeight)
    $displayName = [string]$inputData.textContent
  }}
}}

Apply-Common $created $inputData
try {{ $acad.ZoomExtents() }} catch {{ }}

[pscustomobject]@{{
  success = $true
  backend = "com"
  capability = "primitive.create"
  message = "绘图完成。"
  documentName = $doc.Name
  documentPath = $doc.FullName
  changedObjects = @(
    [pscustomobject]@{{
      objectType = $created.ObjectName
      layerName = $created.Layer
      colorIndex = $created.Color
      displayName = $displayName
    }}
  )
}} | ConvertTo-Json -Depth 8 -Compress
"""


def build_command_text(input_data: dict[str, Any]) -> str:
    primitive_type = input_data["primitiveType"]
    base_point = input_data["basePoint"]
    x = float(base_point[0])
    y = float(base_point[1])
    layer = str(input_data.get("layer", "")).strip()
    prefix = f"_.-LAYER\n_M\n{layer}\n\n" if layer else ""

    if primitive_type == "Line":
        length = positive_float(input_data, "length")
        return prefix + f"_.LINE\n{format_point(x, y)}\n{format_point(x + length, y)}\n\n"
    if primitive_type == "Rectangle":
        width = positive_float(input_data, "width")
        height = positive_float(input_data, "height")
        return prefix + (
            "_.PLINE\n"
            f"{format_point(x, y)}\n"
            f"{format_point(x + width, y)}\n"
            f"{format_point(x + width, y + height)}\n"
            f"{format_point(x, y + height)}\n"
            "_CLOSE\n"
        )
    if primitive_type == "Circle":
        radius = positive_float(input_data, "radius") if "radius" in input_data else positive_float(input_data, "diameter") / 2.0
        return prefix + f"_.CIRCLE\n{format_point(x, y)}\n{format_number(radius)}\n"
    if primitive_type == "Text":
        text = str(input_data.get("textContent", "")).replace("\n", " ").strip()
        text_height = positive_float(input_data, "textHeight")
        return prefix + f"_.TEXT\n{format_point(x, y)}\n{format_number(text_height)}\n0\n{text}\n"
    raise ValueError(f"不支持的 primitiveType：{primitive_type}")


def positive_float(data: dict[str, Any], key: str) -> float:
    value = data.get(key)
    if not isinstance(value, (int, float)) or value <= 0:
        raise ValueError(f"{key} 必须是大于 0 的数字。")
    return float(value)


def format_point(x: float, y: float) -> str:
    return f"{format_number(x)},{format_number(y)}"


def format_number(value: float) -> str:
    text = f"{value:.10f}".rstrip("0").rstrip(".")
    return text or "0"


def run_powershell_json(script: str, env: dict[str, str] | None = None) -> int:
    completed = None
    for attempt in range(1, 6):
        completed = subprocess.run(
            ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            env=env,
            check=False,
        )
        combined_output = f"{completed.stderr}\n{completed.stdout}"
        if completed.returncode == 0 or not is_com_busy_error(combined_output):
            break
        time.sleep(0.8 * attempt)

    assert completed is not None
    if completed.returncode != 0:
        return print_json(
            {
                "success": False,
                "errorCode": "PowerShellFailed",
                "errorMessage": (completed.stderr or completed.stdout).strip(),
            },
            exit_code=completed.returncode,
        )

    output = completed.stdout.strip()
    try:
        data = json.loads(output)
    except json.JSONDecodeError:
        data = {"success": True, "rawOutput": output}
    return print_json(data, exit_code=0 if data.get("success", True) else 1)


def is_com_busy_error(text: str) -> bool:
    return "RPC_E_CALL_REJECTED" in text or "Call was rejected by callee" in text


def fail(error_code: str, message: str) -> int:
    return print_json({"success": False, "errorCode": error_code, "errorMessage": message}, exit_code=1)


def print_json(data: dict[str, Any], exit_code: int = 0) -> int:
    print(json.dumps(data, ensure_ascii=False, indent=2))
    return exit_code


if __name__ == "__main__":
    raise SystemExit(main())
