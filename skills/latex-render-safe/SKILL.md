---
name: latex-render-safe
description: Produce math-heavy answers in a KaTeX-safe format using sentence-plus-display-block output so formulas reliably render in Codex, ChatGPT, and Markdown viewers. Use when Codex writes explanations, derivations, proofs, worked solutions, problem statements, answer keys, or any response containing mathematical formulas that should be recognized by the UI.
---

# LaTeX Render Safe

## 目标

让所有数学公式都以稳定可识别的 Markdown + LaTeX 形式输出，优先使用“说明句 + 独立公式块”的方案，避免出现“看起来像公式，但页面不渲染”的情况。

## 输出规则

1. 默认不要使用行内公式，改成“先写一句说明，再给一个独立公式块”。
2. 独立公式统一用 `$$...$$`，并单独成段，前后各留空行。
3. 只有在无法拆成句子时，才使用 `$...$` 作为最后手段。
4. 不要输出裸露的 LaTeX 片段，例如直接写 `\dfrac{a}{b}`、`\sum`、`\int`，除非它本身已经被 `$` 或 `$$` 包裹。
5. 不要在代码块里写需要渲染的公式。
6. 不要混用多种定界符风格；优先只用 `$$...$$`。
7. 如果原始内容里出现 `\(...\)` 或 `\[...\]`，在最终输出前转换为独立公式块。

## 组织方式

1. 先给一句自然语言说明。
2. 再给一个独立公式块。
3. 如果同一段中有多个公式，拆成多个独立公式块。
4. 列表中的公式尽量单独成项，不要塞进同一行。

## 输出前检查

- 每个公式是否都有成对定界符。
- 块级公式是否独占一段。
- 是否把本应渲染的内容误放进了代码块。
- 是否把段落内公式改写成了“说明句 + 公式块”。

## 典型示例

先说明结论，再给公式：

$$
y^{(n)}=\frac{n!}{2}\left(\frac{1}{(1-x)^{n+1}}+\frac{(-1)^n}{(1+x)^{n+1}}\right)
$$

如果必须保留短语中的数学符号，也优先改写成独立块，而不是在段落中夹杂公式。
