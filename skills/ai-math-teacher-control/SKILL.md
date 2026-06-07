---
name: ai-math-teacher-control
description: 控制本机 AI 数学老师桌面应用，完成出题参数配置、生成题目、创建试卷、读取活动试卷与导出 Word 试卷。
---

# AI Math Teacher Control

## 概述

这个 skill 用来让 Codex 控制本机运行的 AI 数学老师桌面应用。
优先复用桌面应用已经开放的本机接口，而不是模拟前端点击。

## 何时使用

当用户明确提到以下任一意图时使用本 skill：

- 控制“AI 数学老师”桌面应用
- 配置出题参数并生成题目
- 读取当前题目
- 根据当前题目创建活动试卷
- 查看当前活动试卷
- 导出题目卷、答案解析卷
- 围绕 AI 数学老师做 Codex skill / 本机接口联调

如果用户只是讨论数学题本身、分析项目代码，且不需要控制桌面应用实例，则不要使用本 skill。

## 快速流程

优先按下面顺序执行：

1. 确认本机 AI 数学老师桌面应用已经启动，并且你知道 skill 控制接口的 `baseUrl`。
2. 生成题目时，优先直接调用 `problems/generate`。
3. 如果用户希望一步到位建卷，优先在生成时传 `options.createPaperAfterGenerate=true`。
4. 导出前先调用 `papers/active` 确认当前活动试卷内容。
5. 导出时调用 `papers/export-word`，按需选择 `question`、`answer` 或 `both`。

## Base URL 约定

当前实现优先使用以下来源解析 `baseUrl`：

1. 调用脚本时显式传入 `-BaseUrl`
2. 环境变量 `AI_MATH_SKILL_BASE_URL`
3. 调用脚本时传入 `-RuntimeFile`，并从其中读取 `baseUrl`

如果三者都没有，先不要盲调接口，应先向用户确认当前桌面应用的本机地址。

## 推荐调用方式

优先使用脚本：

- 脚本路径：`scripts/invoke-ai-math-teacher-control.ps1`
- 常用动作：`start-dev`、`generate`、`current`、`create-paper`、`active-paper`、`export-word`

开发态联调时，优先使用：

- `-Action start-dev`
- 或在其他动作后追加 `-AutoStartDev`

这样脚本会在缺少可用 runtime 时自动执行 `npm run electron:dev`，等待 runtime 文件与 `/health` 就绪后继续。

如果需要具体请求体示例，读取 [references/api-workflow.md](references/api-workflow.md)。

## 常用操作模板

### 1. 生成题目并自动建卷

先准备 JSON 文件，再调用：

```powershell
powershell -NoProfile -File "C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1" `
  -Action generate `
  -BaseUrl "http://127.0.0.1:43127/api/skill/v1" `
  -JsonFile "C:\path\to\generate.json"
```

### 0. 开发态启动 Electron

```powershell
powershell -NoProfile -File "C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1" `
  -Action start-dev `
  -ProjectRoot "A:\project\the_ai_math_teacher_revised - cn"
```

如果想在调用接口前自动拉起开发态应用，可以这样：

```powershell
powershell -NoProfile -File "C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1" `
  -Action health `
  -AutoStartDev `
  -ProjectRoot "A:\project\the_ai_math_teacher_revised - cn"
```

### 2. 读取当前活动试卷

```powershell
powershell -NoProfile -File "C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1" `
  -Action active-paper `
  -BaseUrl "http://127.0.0.1:43127/api/skill/v1"
```

### 3. 导出题目卷和答案卷

```powershell
powershell -NoProfile -File "C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1" `
  -Action export-word `
  -BaseUrl "http://127.0.0.1:43127/api/skill/v1" `
  -JsonFile "C:\path\to\export.json"
```

## 执行要求

- 默认先走本机 HTTP 接口，不要退回 UI 自动化。
- 修改出题参数时，优先保持请求体最小化，只传本次任务真正需要的字段。
- 导出前应先确认活动试卷，避免误导出旧试卷。
- 如果接口返回 `NO_ACTIVE_PAPER` 或 `EMPTY_CURRENT_PROBLEMS`，应明确告诉用户当前缺少哪一步状态。

## 参考资料

- 接口与请求体示例： [references/api-workflow.md](references/api-workflow.md)
