# Architecture Roadmap

## 目标

这份文档是 `nx-open-cli` 的长期架构基线。后续开发默认沿着这条路线推进，目标不是做几个散命令，而是做一个可长期扩展的 `NX` 后台自动化平台。

核心目标：

- 只控制后台对象和逻辑，不做 `UI` 自动化
- 支撑上千种命令
- 统一 `dry-run / journal / translation` 三类执行方式
- 让后续命令按对象域稳定扩展

## 设计原则

### 1. 后台对象优先

默认控制这些对象层能力：

- 组件
- 刚体
- 碰撞体
- 运动副
- 电机
- 传感器
- `Gantt` 操作
- 逻辑连接

不把“像人一样点页面、拖控件、改窗口状态”作为主路线。

### 2. 命令平台优先

不要继续扩大中央 `switch` 分发器。

目标架构必须支持：

- 命令注册
- 命令发现
- 命令元数据
- 执行方式声明
- 统一输出契约

### 3. 域优先，不按页面优先

命令按对象域组织，而不是按某个对话框或页面组织。

推荐的一级域：

- `session`
- `part`
- `component`
- `gantt`
- `joint`
- `motor`
- `collision`
- `sensor`
- `logic`
- `translation`

## 目标架构

```text
命令入口层
  -> 命令注册与发现层
    -> 应用服务层
      -> 执行器适配层
        -> 基础设施层
```

## 各层职责

### 1. 命令入口层

职责：

- 解析命令行
- 绑定参数
- 输出 JSON
- 调用注册表查找命令

不负责：

- `NX` 业务逻辑
- `journal` 细节
- `STEP/JT` 转换细节

### 2. 命令注册与发现层

职责：

- 维护 `命令路径 -> 处理器` 的映射
- 声明命令的执行方式
- 统一帮助信息和元数据

后续应避免：

- 再在 `Program.cs` 里加大段 `switch`

### 3. 应用服务层

职责：

- 定义业务语义
- 承载共享校验逻辑
- 复用请求/响应模型

示例：

- 读取组件位姿
- 修改 `Gantt` 开始时间
- 变更序列号
- 建立逻辑链接

### 4. 执行器适配层

职责：

- 决定命令最终走哪条执行链

至少要支持：

- `DryRunExecutor`
- `NxJournalExecutor`
- `TranslationExecutor`

### 5. 基础设施层

职责：

- `NX` 环境发现
- `run_journal.exe` 调用
- 临时文件管理
- 路径规范化
- 日志
- 错误码
- JSON 序列化

## 当前架构的问题

当前版本可用，但只适合 `MVP` 阶段，主要问题有：

1. CLI 分发仍然依赖 `switch`
2. CLI 与 journal 维护了两套命令解析
3. 业务逻辑没有抽成共享应用层
4. `STEP/JT` 转换还在独立脚本支线上
5. 命令还没有形成稳定的对象域体系

## 推荐命令命名方式

推荐统一使用：

```text
<domain>.<resource>.<action>
```

例如：

- `component.pose.get`
- `component.move.delta`
- `gantt.operation.list`
- `gantt.operation.set-start-time`
- `gantt.operation.set-sequence-number`
- `gantt.link.create`
- `translation.jt.export`

CLI 对外仍可保留短命令风格，但内部注册表应使用稳定命名。

## 推荐目录结构

```text
NxOpenCli/
├─ Program.cs
├─ Contracts/
├─ Registry/
├─ Application/
│  ├─ Session/
│  ├─ Part/
│  ├─ Component/
│  ├─ Gantt/
│  ├─ Joint/
│  ├─ Motor/
│  ├─ Collision/
│  ├─ Sensor/
│  ├─ Logic/
│  └─ Translation/
├─ Executors/
├─ Infrastructure/
└─ Commands/
```

说明：

- `Contracts`：请求、响应、错误码、枚举
- `Registry`：命令注册表与元数据
- `Application`：对象域业务逻辑
- `Executors`：执行方式适配层
- `Infrastructure`：文件、进程、环境、序列化
- `Commands`：CLI 入口适配

## 扩展规则

后续新增命令默认遵循：

1. 先归类到对象域
2. 先决定执行方式
3. 先补共享请求/响应模型
4. 再写处理器
5. 最后接到 CLI 入口

不要这样做：

- 直接在 `Program.cs` 里新增大量分支
- 先写临时脚本，后面再考虑统一
- 让 CLI 和 journal 各自实现一遍命令语义

## 迁移顺序

建议的实际演进顺序：

1. 先抽命令注册表
2. 再抽共享请求/响应模型
3. 再抽执行器接口
4. 先迁移 `component.*`
5. 再新增 `gantt.*`
6. 最后把 `translation.*` 并进统一命令平台

## 当前优先级

按照当前项目方向，后续优先做：

1. `component.*`
2. `gantt.*`
3. `joint.*`
4. `motor.*`
5. `collision.*`
6. `sensor.*`
7. `logic.*`

原因：

- 当前最关键的是对象控制与序列逻辑控制
- 这些能力最贴近机电概念设计和仿真调试主线

## Definition of Done

一个新命令只有满足下面条件，才算接入完成：

1. 已归类到明确对象域
2. 已声明执行方式
3. 已返回统一 JSON 结果
4. 已具备 dry-run 或明确说明为何只能真实执行
5. 已完成至少一次本机验证
6. 已更新 `SKILL.md` 或相关 reference 文档
