---
name: math-word-exam
description: Create DOCX mathematics exam papers, answer sheets, and problem sets with native Word equation rendering (OMML). Use when Codex needs to produce or edit .docx math test papers, answer keys, or Word documents containing advanced formulas that must render cleanly in Word, including fractions, radicals, limits, integrals, sums, matrices, aligned derivations, piecewise expressions, or when the default math-exam workflow should generate question and answer papers together and adapt to different LibreOffice runtimes.
---

# Math Word Exam

## 目标

创建适合打印和发放的 Word 数学试卷，默认同时输出题目卷与答案卷，并确保高级公式在 Word 里以原生公式对象渲染，而不是图片或纯文本。

## 默认工作流

1. 当任务涉及 `.docx` 数学试卷时，优先走 `documents` skill 的创建/编辑 + render-and-verify 流程。
2. 先组织成试卷数据，再调用 `scripts/export_word_exam.py` 导出 Word。
3. 导出后先跑 `scripts/inspect_word_exam.py` 做结构校验；环境支持时再加 `--render` 走 PNG 验证，脚本会自动寻找可用的 LibreOffice 运行时。
4. 所有复杂公式都用 Word 原生公式对象表示，优先 OMML；不要把公式转成图片。
5. 如果出现渲染不稳，先把题面和解析改成“句子 + 独立公式块”，再重新导出。

## 试卷结构

默认顺序如下，用户未特别说明时不要擅自省略：

1. 标题区：试卷名称、适用范围、时间、总分、题型说明。
2. 注意事项：作答要求、评分说明、草稿提示。
3. 题目区：按题号分组，必要时分大题、小题。
4. 答案卷：单独输出，包含关键步骤、标准结果和必要的推导。

## 公式规则

1. 题面与答案中的所有高级数学表达式都应使用 Word 公式对象。
2. 行内只有非常短的符号才允许放在正文中，其余尽量拆成独立公式段。
3. 对于分式、根式、积分、极限、求和、矩阵、分段函数、对齐推导，优先使用独立显示公式。
4. 不要把公式拍成截图，也不要把 LaTeX 直接当纯文本交付。
5. 如果需要从 LaTeX 书写稿生成 DOCX，最终结果仍必须是 Word 可编辑公式。

## 排版规则

1. 题目卷和答案卷默认分开输出，除非用户要求合并。
2. 公式上下留足呼吸感，避免贴边和压行。
3. 每题编号统一，层级清晰，避免题干和公式挤在同一行。
4. 答案卷要保留必要步骤，但不要把草稿推理堆成难以阅读的长段落。

## 内置脚本

- `scripts/export_word_exam.py`：从试卷 JSON 生成题目卷和答案卷 DOCX。
- `scripts/inspect_word_exam.py`：检查 Word 里的 OMML、基础结构和失败占位符；环境允许时可直接触发渲染校验。
- `scripts/resolve_word_runtime.py`：自动发现系统或 skill 内的 LibreOffice 运行时，并把它喂给渲染流程。

## 已验证经验

1. 已实测过 20 题中等难度不定积分专项卷，题目卷与答案卷都能稳定写入 Word 原生公式对象。
2. 解析质量最稳的写法是“先写一句话，再放一个独立公式块”，不要把长公式硬塞进段落中间。
3. 一旦发现公式漏渲染、乱码或版面挤压，优先检查是否把复杂 LaTeX 当作正文内联输出。
4. 出卷后先做结构校验，再做渲染校验；若当前环境缺少 LibreOffice，只保留结构校验结果并明确说明。

## 质量检查

在交付前检查以下内容：

- 页面有没有裁切、重叠、错位。
- 公式是否以 Word 原生公式呈现。
- 复杂公式是否被错误降级成普通文本或图片。
- 题目卷与答案卷是否分离正确。
- 试卷编号、标题、页眉页脚是否一致。

## 典型触发

- “帮我生成一份 Word 数学试卷”
- “出一套 Word 版高数试卷和答案卷”
- “把这些题整理成 DOCX 试卷，公式要能正常渲染”
- “生成可打印的数学考试 Word 文档”
