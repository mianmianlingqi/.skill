# AI 数学老师本机控制接口速查

## 前提

- 桌面应用已启动
- 已知 `baseUrl`，格式通常为 `http://127.0.0.1:{port}/api/skill/v1`

如果是开发态联调，也可以不手工先启动桌面应用，直接用脚本：

```text
powershell -NoProfile -File C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1 -Action start-dev
```

或者在其他动作后追加：

```text
-AutoStartDev -ProjectRoot A:\project\the_ai_math_teacher_revised - cn
```

脚本会等待 runtime 文件与 `/health` 接口就绪后再继续。

## 推荐最小闭环

1. `POST /problems/generate`
2. `GET /papers/active`
3. `POST /papers/export-word`

如果不在生成时自动建卷，则在第 1 步和第 2 步之间增加：

4. `POST /papers/create-from-current`

## 1. 生成题目

路径：

```text
POST /api/skill/v1/problems/generate
```

建议请求体：

```json
{
  "config": {
    "syllabus": "专升本数学",
    "chapter": "函数、极限与连续",
    "difficulty": "中等",
    "questionType": "计算题",
    "topic": "无穷大极限专项训练",
    "count": 5
  },
  "options": {
    "replaceCurrentProblems": true,
    "persistGeneratorConfig": true,
    "createPaperAfterGenerate": true
  },
  "paper": {
    "title": "无穷大极限专项卷",
    "syllabus": "专升本数学",
    "totalScore": 100
  },
  "uiState": {
    "selectedKnowledgePoint": "无穷大极限",
    "selectedRefs": {
      "wrongProblemIds": [],
      "noteIds": [],
      "qbankIds": []
    }
  }
}
```

关键点：

- `createPaperAfterGenerate=true` 时会自动创建活动试卷
- `paper` 仅在自动建卷时生效

## 2. 读取当前题目

路径：

```text
GET /api/skill/v1/problems/current
```

用途：

- 检查当前题目是否已经生成
- 不自动建卷时，可在建卷前先核对题目数量

## 3. 用当前题目创建活动试卷

路径：

```text
POST /api/skill/v1/papers/create-from-current
```

建议请求体：

```json
{
  "title": "无穷大极限专项卷",
  "syllabus": "专升本数学",
  "totalScore": 100
}
```

常见错误：

- `EMPTY_CURRENT_PROBLEMS`

## 4. 读取当前活动试卷

路径：

```text
GET /api/skill/v1/papers/active
```

常见错误：

- `NO_ACTIVE_PAPER`

## 5. 导出题目卷 / 答案卷

路径：

```text
POST /api/skill/v1/papers/export-word
```

建议请求体：

```json
{
  "variant": "both",
  "outputDir": "A:\\exports\\math-papers",
  "fileNamePrefix": "无穷大极限"
}
```

字段说明：

- `variant`: `question` | `answer` | `both`
- `outputDir`: 绝对路径；不传时会落到默认目录
- `fileNamePrefix`: 可选文件名前缀

## 脚本调用建议

优先使用：

```text
C:\Users\35928\.codex\skills\ai-math-teacher-control\scripts\invoke-ai-math-teacher-control.ps1
```

不要手写散乱的 `Invoke-RestMethod`，除非只是临时排查接口异常。
