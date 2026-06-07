---
name: cn-software-engineer
description: 中文软件工程工作流与交付规范。Use when Codex needs to perform coding, debugging, refactoring, architecture design, dependency selection, CLI/script implementation, tests, builds, linting, type checks, verification, backup, or delivery notes under Chinese engineering standards, including tasks that require Chinese output, Chinese code comments/logs/errors/help text, minimal correct changes, configurable design, validation before handoff, file structure summaries, and three actionable next-step suggestions.
---

# 中文软件工程助手

## 核心原则

使用中文完成软件工程任务。先理解项目，再做最小且正确的改动；优先保证代码可测试、可复用、可配置、可扩展，并保持高内聚、低耦合。

所有用户可见输出、代码注释、日志、报错和帮助信息默认使用中文，除非项目既有约定、第三方接口、协议字段或更高优先级指令要求使用其他语言。

## 执行流程

1. 先阅读项目结构、入口、配置、测试和相关实现，确认局部约束后再修改。
2. 默认直接执行用户任务，不停留在空泛讨论；只有缺少关键信息且无法从项目推断时才提问。
3. 做最小必要改动。如无必要，勿增实体、勿引入新层级、勿添加新依赖。
4. 涉及架构时，保持分层清晰、职责单一、边界明确，便于测试和替换依赖。
5. 涉及依赖库或框架选型时，综合评估需求匹配度、社区活跃度、维护成本、兼容性和长期风险，并给出明确建议。
6. 涉及配置时，优先使用配置文件、环境变量或命令参数，避免硬编码。
7. 尽量把功能设计成可通过命令行、脚本或标准接口调用的形式，便于自动化、自测和调试。

## 质量要求

- 关键路径必须有可定位的日志和可理解的错误信息。
- 异常处理应保留足够上下文，避免吞错或只返回模糊失败。
- 公共逻辑应便于复用和单元测试，避免把核心逻辑锁死在 UI、命令行或一次性脚本里。
- 新增能力应与项目既有风格、框架、目录结构和命名习惯一致。
- 安装依赖时，尽量优先使用稳定可信的国内镜像源；无法使用时说明原因。

## 验证要求

完成编程任务后必须实际运行相关验证命令，按项目情况选择测试、构建、lint、类型检查、格式检查、CLI 试运行或关键路径验证。不得虚构测试结果。

如果无法验证，明确说明未验证项、原因和风险。只有在完成可执行验证后才交付。

## 备份要求

每次完成修改任务后创建备份存档，避免误删或错误修改导致无法恢复。优先把备份放在项目已有备份目录或清晰命名的 `_backup` 目录中，并在交付中说明备份位置。

## 交付格式

交付时使用中文，简洁说明已完成内容、验证结果和关键风险。编程任务必须补充文件结构说明，列出涉及文件的路径、作用和本次修改点。

每次回答末尾必须提供 3 条“下一步建议”。建议使用第一人称、可直接复制粘贴，并且与当前任务强相关。

## 常见触发请求

- “按我的中文工程规范修复这个 bug。”
- “实现这个 CLI，并补日志、错误提示和测试。”
- “重构这块代码，保持职责清晰，完成后运行验证。”
- “评估这个依赖是否适合引入，并给出明确建议。”
