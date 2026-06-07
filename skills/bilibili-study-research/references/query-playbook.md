# B 站检索模板与筛选规则

## 一、查询词模板

把主题词和下列词组合，优先分批搜索。

### 1. 入门词

- 入门
- 教程
- 保姆级
- 从零开始
- 基础教学

示例：

- `Process Simulate 入门 site:bilibili.com`
- `TIA Portal 保姆级 教程 site:bilibili.com`

### 2. 实战词

- 实战
- 项目
- 案例
- 虚拟调试
- 完整流程

示例：

- `Process Simulate 虚拟调试 实战 site:bilibili.com`
- `PLC 传送带 项目 实战 site:bilibili.com`

### 3. 系列词

- 系列
- 合集
- 全集
- 连载
- 课程

示例：

- `NX 运动仿真 系列 site:bilibili.com`
- `机器人离线编程 合集 site:bilibili.com`

### 4. 版本词

- V16
- 16.1
- V17
- 2024
- 2025

示例：

- `Process Simulate 16.1 教程 site:bilibili.com`
- `博途 V17 教程 site:bilibili.com`

### 5. 结果词

- 问题排查
- 常见报错
- 调试
- 联调
- 技巧

示例：

- `Process Simulate 传送带 调试 site:bilibili.com`
- `NX 刚体 重力 技巧 site:bilibili.com`

## 二、筛选规则

每个候选至少从这 6 个维度判断：

1. 匹配度：是否直接回答用户主题
2. 完整度：单集碎片，还是系列课程
3. 实操度：有没有实际演示、项目、步骤
4. 版本清晰度：是否说明软件版本、场景
5. 持续性：UP 主是否长期做该方向
6. 信噪比：是否标题党、营销、低信息密度

## 三、推荐优先级

优先保留：

- 系列课或合集
- 版本明确的视频
- 带项目实战的视频
- UP 主长期深耕同一方向的视频
- 能形成学习路径的候选

优先淘汰：

- 标题很大但内容很浅
- 只有软件展示，没有步骤
- 明显搬运或内容重复
- 版本过旧且无迁移价值

## 四、建议输出模板

### 推荐清单

| 标题 | UP 主 | 适合阶段 | 特点 | 推荐理由 | 链接 |
| --- | --- | --- | --- | --- | --- |

### 观看顺序

1. 入门理解
2. 上手实操
3. 项目实战
4. 排障补充

## 五、脚本增强检索

推荐先用脚本生成候选报告，再人工或由 Codex 二次判断：

```powershell
python "C:\Users\35928\.codex\skills\bilibili-study-research\scripts\bilibili_super_search.py" "主题词" --required "核心词" --nice "加分词" --pages 1 --limit 20 --out "报告.md"
```

常用参数：

- `--query`：追加自定义查询词，可重复
- `--required`：核心必备词，缺失会降权
- `--nice`：加分词，命中会提高排名
- `--negative`：风险词，命中会降权
- `--subtitles`：尝试读取候选视频字幕
- `--min-score`：最低输出评分，默认 35，用于过滤明显跑题结果
- `--format json/csv/md`：切换导出格式

推荐检索策略：

1. 第一轮不开字幕，快速拿 20 到 50 个候选
2. 第二轮对前 20 个启用 `--subtitles`
3. 最终输出 5 到 8 个最值得看的视频
