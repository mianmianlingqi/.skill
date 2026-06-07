---
name: bilibili-study-research
description: Targeted discovery, screening, and curation of Bilibili learning videos for Chinese-language study topics. Use when Codex needs to search B站/Bilibili for tutorials, course series, project walkthroughs, industrial software training, PLC/robotics/CAD/CAE/CAM videos, software engineering learning playlists, or any request to整理学习视频、筛选高质量教程、规划观看顺序、比较多个UP主课程。 For latest or best video recommendations, always browse because B站 results and channel quality change over time.
---

# Bilibili Study Research

## 目标

把“去 B 站找视频”这件事变成一套稳定流程：先定向搜索，再筛选，再整理成可执行学习清单，而不是只丢几个链接。

## 快速使用

优先使用脚本做第一轮召回和重排序：

```powershell
python "C:\Users\35928\.codex\skills\bilibili-study-research\scripts\bilibili_super_search.py" "Process Simulate 传送带" --required "Process Simulate" --nice "虚拟调试" --nice "传送带" --pages 1 --limit 10 --out "A:\工业学习档案\tmp\bilibili_report.md"
```

脚本能力：

- 多查询词自动扩展
- BVID 去重
- 标题、简介、标签、UP 主、播放、收藏、点赞综合评分
- 可选 `--subtitles` 尝试读取字幕做精筛
- 支持 `md/json/csv` 导出

## 工作流

1. 先明确检索目标。
   记录主题、学习阶段、软件版本、偏理论还是偏实操、是否需要中文、是否接受长系列课程。

2. 再构造查询矩阵。
   优先使用：
   - `scripts/bilibili_super_search.py` 做自动召回
   - `domains=["bilibili.com"]` 的网页搜索
   - 或 `site:bilibili.com` 查询
   - 同时组合主题词、软件版本词、教学词、结果词
   具体模板见 [references/query-playbook.md](references/query-playbook.md)。

3. 分批搜索，不要一次只搜一个宽泛关键词。
   每批至少覆盖：
   - 入门词
   - 实战词
   - 系列/合集词
   - 版本词

4. 打开候选结果后做质量筛选。
   至少检查：
   - 标题是否贴题
   - UP 主是否长期做该方向
   - 是否是系列/合集，还是单条碎片视频
   - 是否注明软件版本、项目背景、章节结构
   - 是否偏营销、搬运、标题党
   评分维度见 [references/query-playbook.md](references/query-playbook.md)。

5. 去重并按学习目的分组。
   常用分组：
   - 入门理解
   - 上手操作
   - 项目实战
   - 深入专题
   - 排障/补充

6. 最终输出结构化结果，而不是裸链接。
   默认输出：
   - 检索范围与假设
   - 推荐视频清单表
   - 推荐观看顺序
   - 每个候选的入选理由
   - 明显风险或缺口

## 输出格式

默认使用一个精简表格，字段尽量包含：

- 标题
- UP 主
- 主题匹配度
- 适合阶段
- 是否系列
- 偏理论/偏实操
- 推荐理由
- 链接

如果用户要“学习路线”，在表格后补：

1. 先看什么
2. 再看什么
3. 哪些视频只当补充

## 特别规则

- B 站官方开放平台没有稳定承诺的公开视频搜索 OpenAPI；脚本使用的是网页端搜索接口，要把它视为高价值但可能变化的通道。
- 如果脚本失败，立即回退到网页搜索、站内搜索或浏览器自动化，不要卡在接口层。
- 用户要求“最新”“最近”“现在值得看”时，必须实际浏览搜索结果，不要凭记忆推荐。
- 遇到高投入主题，比如工业软件、PLC、机器人、NX、Process Simulate、TIA Portal，优先推荐系列课、项目实战、版本明确的视频。
- 同一主题如果候选很多，优先保留 3 到 8 个，不要给用户堆一长串链接。
- 如果检索主题很窄，允许把“官方文档 + B 站视频”混合整理，但要明确标注哪些是视频、哪些是文档。
- 如果搜索结果质量明显不足，要明确说“B站该主题高质量内容不足”，并给替代搜索词或替代平台建议。
 - 使用 `--subtitles` 时只对候选视频逐个尝试字幕读取；不要声称具备全站字幕索引。

## 何时读取参考文件

- 需要构造查询词时：读取 [references/query-playbook.md](references/query-playbook.md)
- 需要给候选视频打分时：读取 [references/query-playbook.md](references/query-playbook.md)
