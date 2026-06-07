#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
from datetime import datetime
from pathlib import Path


def _find_repo_root(explicit_root: str | None = None) -> Path:
    """尽量自动找到当前数学老师项目根目录。"""

    if explicit_root:
        candidate = Path(explicit_root).expanduser().resolve()
        if (candidate / 'electron' / 'wordExport.mjs').exists():
            return candidate
        raise FileNotFoundError(f'指定的 repo-root 不包含 electron/wordExport.mjs: {candidate}')

    checked: set[Path] = set()
    candidates: list[Path] = []

    for base in [Path.cwd(), *Path.cwd().parents]:
        if base not in checked:
            candidates.append(base)
            checked.add(base)

    for hint in [Path('A:/project'), Path('D:/project'), Path('C:/project')]:
        if hint.exists() and hint not in checked:
            candidates.append(hint)
            checked.add(hint)

    for candidate in candidates:
        target = candidate / 'electron' / 'wordExport.mjs'
        if target.exists():
            return candidate

    for hint in [Path('A:/project'), Path('D:/project'), Path('C:/project')]:
        if not hint.exists():
            continue
        for child in hint.iterdir():
            target = child / 'electron' / 'wordExport.mjs'
            if target.exists():
                return child

    raise FileNotFoundError(
        '未找到项目根目录，请显式传入 --repo-root，且该目录下必须存在 electron/wordExport.mjs。'
    )


def _read_paper_payload(path: str) -> dict:
    source = Path(path)
    if not source.exists():
        raise FileNotFoundError(f'试卷 JSON 不存在: {source}')
    return json.loads(source.read_text(encoding='utf-8-sig'))


def _normalize_question(item: dict, index: int, default_score: float) -> dict:
    question = dict(item or {})
    question['order'] = int(question.get('order') or index + 1)
    question['score'] = question.get('score') if isinstance(question.get('score'), (int, float)) else default_score
    question['question'] = str(question.get('question') or '').strip()
    question['answer'] = str(question.get('answer') or '').strip()
    question['explanation'] = str(question.get('explanation') or '').strip()
    question['options'] = [
        str(option).strip()
        for option in (question.get('options') or [])
        if str(option).strip()
    ]
    if 'difficulty' in question and question['difficulty'] is not None:
        question['difficulty'] = str(question['difficulty'])
    if 'syllabus' in question and question['syllabus'] is not None:
        question['syllabus'] = str(question['syllabus'])
    if 'questionType' in question and question['questionType'] is not None:
        question['questionType'] = str(question['questionType'])
    return question


def _normalize_paper(payload: dict) -> dict:
    paper = dict(payload or {})
    questions = paper.get('questions') or []
    if not isinstance(questions, list) or not questions:
        raise ValueError('试卷 JSON 中必须包含非空 questions 数组。')

    title = str(paper.get('title') or 'AI 数学老师标准试卷').strip()
    syllabus = str(paper.get('syllabus') or '专升本数学').strip()
    total_score = paper.get('totalScore')
    if not isinstance(total_score, (int, float)) or total_score <= 0:
        total_score = 100

    default_score = round(float(total_score) / len(questions), 2)
    normalized_questions = []
    for index, item in enumerate(questions):
        if not isinstance(item, dict):
            raise TypeError(f'questions[{index}] 必须是对象。')
        normalized_questions.append(_normalize_question(item, index, default_score))

    return {
        **paper,
        'title': title,
        'syllabus': syllabus,
        'totalScore': total_score,
        'questions': normalized_questions,
    }


def _build_node_command() -> list[str]:
    js_code = r"""
import fs from 'fs/promises';
import path from 'path';
import { pathToFileURL } from 'url';

const repoRoot = process.env.MATH_WORD_EXAM_REPO_ROOT;
const paperPath = process.env.MATH_WORD_EXAM_PAPER_JSON;
const outDir = process.env.MATH_WORD_EXAM_OUTPUT_DIR;
const variantArg = process.env.MATH_WORD_EXAM_VARIANT || 'both';
const prefixArg = process.env.MATH_WORD_EXAM_PREFIX || '';

if (!repoRoot || !paperPath || !outDir) {
  throw new Error('缺少 Word 试卷导出所需环境变量。');
}

const moduleUrl = pathToFileURL(path.join(repoRoot, 'electron', 'wordExport.mjs')).href;
const { buildPaperWordBuffers } = await import(moduleUrl);
const paper = JSON.parse(await fs.readFile(paperPath, 'utf8'));
const logger = console;

const { questionBuffer, answerBuffer } = await buildPaperWordBuffers(paper, { logger });
await fs.mkdir(outDir, { recursive: true });

const safeTitle = String(paper.title || 'AI 数学老师标准试卷')
  .replace(/[\\/:*?"<>|]/g, '_')
  .replace(/\s+/g, '_')
  .slice(0, 80);
const safePrefix = String(prefixArg || '').trim() ? String(prefixArg).trim().replace(/[\\/:*?"<>|]/g, '_').replace(/\s+/g, '_').slice(0, 40) + '_' : '';
const stamp = new Date().toISOString().replace(/[-:]/g, '').replace(/\.\d{3}Z$/, '').replace('T', '_').slice(0, 15);

const targets = [];
if (variantArg === 'both' || variantArg === 'question') {
  targets.push({
    variant: 'question',
    buffer: questionBuffer,
    filename: `${safePrefix}${safeTitle}_${stamp}_题目卷.docx`,
  });
}
if (variantArg === 'both' || variantArg === 'answer') {
  targets.push({
    variant: 'answer',
    buffer: answerBuffer,
    filename: `${safePrefix}${safeTitle}_${stamp}_答案卷.docx`,
  });
}

const files = [];
for (const target of targets) {
  const filePath = path.join(outDir, target.filename);
  await fs.writeFile(filePath, target.buffer);
  files.push({
    variant: target.variant,
    filename: target.filename,
    path: filePath,
    size: target.buffer.length,
  });
}

process.stdout.write(JSON.stringify({
  title: paper.title,
  totalQuestions: Array.isArray(paper.questions) ? paper.questions.length : 0,
  outputDir: outDir,
  files,
}, null, 2));
""".strip()

    return [
        'node',
        '--input-type=module',
        '-e',
        js_code,
    ]


def main() -> int:
    parser = argparse.ArgumentParser(description='从试卷 JSON 导出 Word 数学试卷。')
    parser.add_argument('--paper-file', required=True, help='试卷 JSON 文件路径。')
    parser.add_argument('--output-dir', default=None, help='输出目录；默认写入项目 exports/math-word-exam 下。')
    parser.add_argument('--repo-root', default=None, help='项目根目录，必须包含 electron/wordExport.mjs。')
    parser.add_argument('--variant', choices=['question', 'answer', 'both'], default='both', help='导出类型。')
    parser.add_argument('--prefix', default='', help='可选文件名前缀。')
    args = parser.parse_args()

    repo_root = _find_repo_root(args.repo_root)
    paper = _normalize_paper(_read_paper_payload(args.paper_file))

    if args.output_dir:
        output_dir = Path(args.output_dir).expanduser().resolve()
    else:
        stamp = datetime.now().strftime('%Y-%m-%d_%H%M%S')
        output_dir = repo_root / 'exports' / 'math-word-exam' / stamp

    with tempfile.NamedTemporaryFile('w', suffix='.json', delete=False, encoding='utf-8') as temp_file:
        json.dump(paper, temp_file, ensure_ascii=False, indent=2)
        paper_json = Path(temp_file.name)

    try:
        command = _build_node_command()
        env = os.environ.copy()
        env['MATH_WORD_EXAM_REPO_ROOT'] = str(repo_root)
        env['MATH_WORD_EXAM_PAPER_JSON'] = str(paper_json)
        env['MATH_WORD_EXAM_OUTPUT_DIR'] = str(output_dir)
        env['MATH_WORD_EXAM_VARIANT'] = args.variant
        env['MATH_WORD_EXAM_PREFIX'] = args.prefix
        completed = subprocess.run(command, check=False, capture_output=True, text=True, encoding='utf-8', env=env)
        if completed.stdout:
            print(completed.stdout)
        if completed.returncode != 0:
            if completed.stderr:
                print(completed.stderr, file=sys.stderr)
            raise RuntimeError(f'Word 试卷导出失败，退出码 {completed.returncode}')
        if completed.stderr:
            print(completed.stderr, file=sys.stderr)
        return 0
    finally:
        try:
            paper_json.unlink(missing_ok=True)
        except Exception:
            pass


if __name__ == '__main__':
    raise SystemExit(main())
