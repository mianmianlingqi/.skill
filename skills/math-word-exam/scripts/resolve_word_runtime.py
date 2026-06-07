#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import shutil
import sys
from pathlib import Path


def _skill_root() -> Path:
    return Path(__file__).resolve().parents[1]


def _expand_path(value: str | None) -> Path | None:
    if not value:
        return None
    return Path(value).expanduser()


def _candidate_executables(root: Path) -> list[Path]:
    if root.is_file():
        return [root]

    candidates = [
        root / 'soffice.exe',
        root / 'soffice',
        root / 'program' / 'soffice.exe',
        root / 'program' / 'soffice',
        root / 'bin' / 'soffice',
        root / 'Contents' / 'MacOS' / 'soffice',
    ]
    return [candidate for candidate in candidates if candidate.exists() and candidate.is_file()]


def _dedupe(paths: list[Path]) -> list[Path]:
    seen: set[str] = set()
    result: list[Path] = []
    for item in paths:
        key = str(item.resolve() if item.exists() else item)
        if key in seen:
            continue
        seen.add(key)
        result.append(item)
    return result


def resolve_libreoffice_runtime(explicit_soffice_path: str | None = None) -> dict:
    checked: list[dict[str, str]] = []
    skill_root = _skill_root()

    def record(source: str, candidate: Path) -> None:
        checked.append({
            'source': source,
            'path': str(candidate),
        })

    def accept(source: str, candidate: Path) -> dict:
        resolved = candidate.resolve()
        return {
            'found': True,
            'source': source,
            'sofficePath': str(resolved),
            'binDir': str(resolved.parent),
            'pathPrefix': str(resolved.parent),
            'checked': checked,
        }

    explicit = _expand_path(explicit_soffice_path)
    if explicit is not None:
        for candidate in _candidate_executables(explicit):
            record('explicit', candidate)
            if candidate.exists():
                return accept('explicit', candidate)
        return {
            'found': False,
            'reason': f'未找到显式指定的 LibreOffice 可执行文件: {explicit}',
            'checked': checked,
        }

    env_soffice = _expand_path(os.environ.get('MATH_WORD_EXAM_SOFFICE'))
    if env_soffice is not None:
        for candidate in _candidate_executables(env_soffice):
            record('env:MATH_WORD_EXAM_SOFFICE', candidate)
            if candidate.exists():
                return accept('env:MATH_WORD_EXAM_SOFFICE', candidate)

    env_home = _expand_path(os.environ.get('MATH_WORD_EXAM_LIBREOFFICE_HOME'))
    if env_home is not None:
        for candidate in _dedupe(_candidate_executables(env_home)):
            record('env:MATH_WORD_EXAM_LIBREOFFICE_HOME', candidate)
            if candidate.exists():
                return accept('env:MATH_WORD_EXAM_LIBREOFFICE_HOME', candidate)

    for bundled_root in _dedupe([
        skill_root / 'runtime' / 'LibreOffice',
        skill_root / 'runtime' / 'libreoffice',
        skill_root / 'runtime',
    ]):
        for candidate in _candidate_executables(bundled_root):
            record('skill:runtime', candidate)
            if candidate.exists():
                return accept('skill:runtime', candidate)

    for path_name in ('soffice', 'soffice.exe', 'libreoffice', 'libreoffice.exe'):
        resolved = shutil.which(path_name)
        if resolved:
            candidate = Path(resolved)
            record('path', candidate)
            return accept('path', candidate)

    if sys.platform == 'win32':
        windows_roots = [
            Path(os.environ.get('ProgramFiles', r'C:\\Program Files')) / 'LibreOffice' / 'program',
            Path(os.environ.get('ProgramFiles(x86)', r'C:\\Program Files (x86)')) / 'LibreOffice' / 'program',
            Path(os.environ.get('ProgramFiles', r'C:\\Program Files')) / 'Collabora Office' / 'program',
            Path(os.environ.get('ProgramFiles(x86)', r'C:\\Program Files (x86)')) / 'Collabora Office' / 'program',
        ]
        for root in windows_roots:
            for candidate in _candidate_executables(root):
                record('windows', candidate)
                if candidate.exists():
                    return accept('windows', candidate)
    elif sys.platform == 'darwin':
        mac_roots = [
            Path('/Applications/LibreOffice.app/Contents/MacOS'),
            Path('/Applications/LibreOffice.app/Contents/Frameworks'),
        ]
        for root in mac_roots:
            for candidate in _candidate_executables(root):
                record('macos', candidate)
                if candidate.exists():
                    return accept('macos', candidate)
    else:
        linux_roots = [
            Path('/usr/bin'),
            Path('/usr/local/bin'),
            Path('/snap/bin'),
            Path('/opt/libreoffice/program'),
            Path('/opt/libreoffice'),
        ]
        for root in linux_roots:
            for candidate in _candidate_executables(root):
                record('linux', candidate)
                if candidate.exists():
                    return accept('linux', candidate)

    return {
        'found': False,
        'reason': (
            '未找到 LibreOffice 可执行文件。请设置 MATH_WORD_EXAM_SOFFICE，'
            '或把便携版放到 skill/runtime/LibreOffice，或安装到系统 PATH。'
        ),
        'checked': checked,
        'skillRoot': str(skill_root),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description='解析 math-word-exam 可用的 LibreOffice 运行时。')
    parser.add_argument('--soffice-path', default=None, help='显式指定 soffice 可执行文件路径。')
    parser.add_argument('--json', action='store_true', help='以 JSON 输出结果。')
    args = parser.parse_args()

    result = resolve_libreoffice_runtime(args.soffice_path)
    if args.json:
        print(json.dumps(result, ensure_ascii=False, indent=2))
    else:
        if result.get('found'):
            print(result['sofficePath'])
        else:
            print(result.get('reason', '未找到 LibreOffice 运行时。'), file=sys.stderr)

    return 0 if result.get('found') else 2


if __name__ == '__main__':
    raise SystemExit(main())
