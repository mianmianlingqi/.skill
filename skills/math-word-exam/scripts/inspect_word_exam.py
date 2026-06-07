#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path
from typing import Iterable
from zipfile import ZipFile
import xml.etree.ElementTree as ET

from resolve_word_runtime import resolve_libreoffice_runtime


NS = {
    'w': 'http://schemas.openxmlformats.org/wordprocessingml/2006/main',
    'm': 'http://schemas.openxmlformats.org/officeDocument/2006/math',
}


def _inspect_docx(docx_path: Path) -> dict:
    if not docx_path.exists():
        raise FileNotFoundError(f'DOCX 不存在: {docx_path}')

    with ZipFile(docx_path, 'r') as zf:
        document_xml = zf.read('word/document.xml')

    root = ET.fromstring(document_xml)
    math_nodes = root.findall('.//m:oMath', NS)
    math_para_nodes = root.findall('.//m:oMathPara', NS)
    title_text = ''.join(root.findtext('.//w:body/w:p/w:r/w:t', default='', namespaces=NS) or '')
    xml_text = document_xml.decode('utf-8', errors='ignore')

    return {
        'path': str(docx_path),
        'exists': True,
        'size': docx_path.stat().st_size,
        'mathCount': len(math_nodes),
        'mathParaCount': len(math_para_nodes),
        'hasMath': len(math_nodes) > 0 or len(math_para_nodes) > 0,
        'hasFailurePlaceholder': '【公式转换失败，请检查公式语法】' in xml_text,
        'titlePreview': title_text[:80],
    }


def _find_default_renderer() -> Path | None:
    home = Path.home()
    cache_root = home / '.codex' / 'plugins' / 'cache'
    if not cache_root.exists():
        return None

    candidates = sorted(cache_root.rglob('render_docx.py'), key=lambda p: p.stat().st_mtime, reverse=True)
    return candidates[0] if candidates else None


def _render_docx(
    renderer: Path,
    docx_path: Path,
    width: int,
    height: int,
    dpi: int | None,
    verbose: bool,
    soffice_bin_dir: str | None,
) -> dict:
    output_dir = docx_path.with_suffix('')
    cmd = [sys.executable, str(renderer), str(docx_path), '--output_dir', str(output_dir)]
    if width:
        cmd.extend(['--width', str(width)])
    if height:
        cmd.extend(['--height', str(height)])
    if dpi:
        cmd.extend(['--dpi', str(dpi)])
    if verbose:
        cmd.append('--verbose')

    env = os.environ.copy()
    env.setdefault('PYTHONUTF8', '1')
    env.setdefault('PYTHONIOENCODING', 'utf-8')
    if soffice_bin_dir:
        env['PATH'] = soffice_bin_dir + os.pathsep + env.get('PATH', '')

    completed = subprocess.run(cmd, check=False, capture_output=True, text=True, encoding='utf-8', env=env)
    png_files = sorted(output_dir.glob('page-*.png'))

    return {
        'renderer': str(renderer),
        'command': cmd,
        'returncode': completed.returncode,
        'stdout': completed.stdout,
        'stderr': completed.stderr,
        'outputDir': str(output_dir),
        'pngCount': len(png_files),
        'pngFiles': [str(path) for path in png_files],
    }


def main(argv: Iterable[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description='检查 Word 数学试卷的结构，并可选执行渲染校验。')
    parser.add_argument('docx', nargs='+', help='要检查的 DOCX 文件。')
    parser.add_argument('--render', action='store_true', help='同时执行 PNG 渲染校验。')
    parser.add_argument('--renderer', default=None, help='render_docx.py 的路径；默认自动查找。')
    parser.add_argument('--soffice-path', default=None, help='显式指定 LibreOffice 的 soffice 可执行文件。')
    parser.add_argument('--width', type=int, default=1600, help='渲染目标宽度。')
    parser.add_argument('--height', type=int, default=2000, help='渲染目标高度。')
    parser.add_argument('--dpi', type=int, default=None, help='手动指定 DPI。')
    parser.add_argument('--verbose', action='store_true', help='打印渲染器的详细输出。')
    args = parser.parse_args(list(argv) if argv is not None else None)

    results = []
    for item in args.docx:
        docx_path = Path(item).expanduser().resolve()
        result = _inspect_docx(docx_path)
        if args.render:
            runtime = resolve_libreoffice_runtime(args.soffice_path)
            if not runtime.get('found'):
                result['render'] = {
                    'available': False,
                    'reason': runtime.get('reason', '未找到 LibreOffice 运行时。'),
                    'checked': runtime.get('checked', []),
                }
                results.append(result)
                continue

            renderer = Path(args.renderer).expanduser().resolve() if args.renderer else _find_default_renderer()
            if renderer is None:
                raise FileNotFoundError('未找到 render_docx.py；请显式指定 --renderer，或先安装/加载 documents skill。')
            result['render'] = _render_docx(
                renderer,
                docx_path,
                args.width,
                args.height,
                args.dpi,
                args.verbose,
                runtime.get('pathPrefix'),
            )
        results.append(result)

    print(json.dumps({'items': results}, ensure_ascii=False, indent=2))

    failed = [item for item in results if item.get('hasFailurePlaceholder') or item.get('mathCount', 0) == 0]
    if failed:
        return 2
    if args.render and any(
        item.get('render', {}).get('available') is False
        or item.get('render', {}).get('returncode') != 0
        or item.get('render', {}).get('pngCount', 0) == 0
        for item in results
    ):
        return 3
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
