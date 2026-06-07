# Word 数学试卷指引

## 交付物默认值

- 默认输出 `题目卷.docx` 和 `答案卷.docx`
- 用户要求时才合并为一个文档
- 标题、题型、总分、考试时间、适用范围必须清晰

## 公式渲染原则

- 使用 Word 原生公式对象
- 优先显示公式而不是行内公式
- 分式、根号、积分、求和、极限、矩阵、分段函数、对齐推导都应作为独立公式段处理
- 不要把公式渲染成图片
- 不要把复杂公式留成纯文本 LaTeX
- 解析里尽量写成“句子 + 独立公式块”，不要把长推导硬塞进同一段正文
- 如果一个段落里塞了太多公式，优先拆成多个短段，避免 Word 自动换行和局部漏渲染

## 版式建议

- 题号左对齐，公式居中或按 Word 公式默认居中
- 题干与公式之间保留足够间距
- 答案卷可以保留关键步骤，但避免把步骤写成密集大段
- 每页保持足够留白，避免公式贴边

## 已验证经验

- 已实测 20 题中等难度不定积分专项卷：题目卷、答案卷都能稳定写入 Word 原生公式对象。
- 当题面较长时，先写短句，再单独放公式，渲染明显更稳。
- 发生乱码、漏渲染或段落挤压时，优先怀疑“内联公式太长”或“把 LaTeX 当正文输出”。
- 出卷后先做结构检查；如果环境有 LibreOffice，再补做 PNG 渲染检查。

## 试卷 JSON 结构

推荐把试卷整理成下面的最小结构，再交给 `scripts/export_word_exam.py`：

```json
{
  "title": "中等难度不定积分专项卷",
  "syllabus": "专升本数学",
  "totalScore": 100,
  "questions": [
    {
      "order": 1,
      "score": 5,
      "question": "求不定积分：$$\\int x e^x\\,dx$$",
      "answer": "$$\\int x e^x\\,dx = e^x(x-1)+C$$",
      "explanation": "先分部积分，再整理得到结果。"
    }
  ]
}
```

## 导出与检查

- 先用 `scripts/export_word_exam.py` 输出 DOCX。
- 再用 `scripts/inspect_word_exam.py` 检查 `m:oMath` 数量、失败占位符和基础结构。
- 环境支持时加 `--render`，脚本会自动调用 `scripts/resolve_word_runtime.py` 发现 LibreOffice。
- 如果本机没有系统安装，也可以把便携版放进 `skill/runtime/LibreOffice`，让同一套脚本自动识别。

## 运行时适配顺序

1. `MATH_WORD_EXAM_SOFFICE`
2. `MATH_WORD_EXAM_LIBREOFFICE_HOME`
3. `skill/runtime/LibreOffice`
4. 系统 `PATH`
5. 常见 Windows / macOS / Linux 安装目录

## 适用场景

- 高数、数学分析、线代、概率统计、专升本数学、考研数学、竞赛训练题
- 任何需要“打印后仍能清晰显示高级公式”的 Word 试卷
