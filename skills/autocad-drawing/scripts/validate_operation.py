#!/usr/bin/env python3
"""校验 AutoCAD COM 绘图 operation。"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Any


SCHEMA = "autocad.operation.v1"
CAPABILITIES = {"primitive.create"}


def main() -> int:
    parser = argparse.ArgumentParser(description="校验 AutoCAD COM 绘图 operation。")
    parser.add_argument("operation", type=Path, help="operation JSON 文件路径")
    args = parser.parse_args()

    errors = validate_file(args.operation)
    if errors:
        for error in errors:
            print(f"错误：{error}", file=sys.stderr)
        return 1

    print("operation 校验通过。")
    return 0


def validate_file(path: Path) -> list[str]:
    if not path.exists():
        return [f"文件不存在：{path}"]

    try:
        data = json.loads(path.read_text(encoding="utf-8-sig"))
    except json.JSONDecodeError as exc:
        return [f"JSON 格式错误：第 {exc.lineno} 行第 {exc.colno} 列，{exc.msg}"]

    return validate_operation(data)


def validate_operation(data: Any) -> list[str]:
    if not isinstance(data, dict):
        return ["operation 根节点必须是对象。"]

    errors: list[str] = []
    if data.get("schema") != SCHEMA:
        errors.append(f"schema 必须是 {SCHEMA}。")

    if not str(data.get("operationId", "")).strip():
        errors.append("operationId 不能为空。")

    capability = data.get("capability")
    if capability not in CAPABILITIES:
        errors.append(f"未知 capability：{capability}。")

    input_data = data.get("input")
    if not isinstance(input_data, dict):
        errors.append("input 必须是对象。")
        return errors

    if capability == "primitive.create":
        validate_primitive(input_data, errors)

    return errors


def validate_primitive(input_data: dict[str, Any], errors: list[str]) -> None:
    primitive_type = input_data.get("primitiveType")
    if primitive_type not in {"Line", "Rectangle", "Circle", "Text"}:
        errors.append("primitiveType 必须是 Line、Rectangle、Circle 或 Text。")
        return

    base_point = input_data.get("basePoint")
    if not (
        isinstance(base_point, list)
        and len(base_point) == 3
        and all(isinstance(item, (int, float)) for item in base_point)
    ):
        errors.append("basePoint 必须是 3 个数字组成的数组。")

    color_index = input_data.get("colorIndex")
    if color_index is not None and (not isinstance(color_index, int) or color_index < 0 or color_index > 256):
        errors.append("colorIndex 必须是 0 到 256 的整数。")

    if primitive_type == "Line":
        require_positive_number(input_data, "length", errors)
    elif primitive_type == "Rectangle":
        require_positive_number(input_data, "width", errors)
        require_positive_number(input_data, "height", errors)
    elif primitive_type == "Circle":
        if "radius" in input_data:
            require_positive_number(input_data, "radius", errors)
        elif "diameter" in input_data:
            require_positive_number(input_data, "diameter", errors)
        else:
            errors.append("Circle 必须提供 radius 或 diameter。")
    elif primitive_type == "Text":
        if not str(input_data.get("textContent", "")).strip():
            errors.append("Text 必须提供 textContent。")
        require_positive_number(input_data, "textHeight", errors)


def require_positive_number(data: dict[str, Any], key: str, errors: list[str]) -> None:
    value = data.get(key)
    if not isinstance(value, (int, float)) or value <= 0:
        errors.append(f"{key} 必须是大于 0 的数字。")


if __name__ == "__main__":
    raise SystemExit(main())
