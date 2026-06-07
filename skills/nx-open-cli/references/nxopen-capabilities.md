# NX Open Capabilities

`NX Open` 理论上可以覆盖很多能力，例如：

- 打开与保存 `PRT`
- 导入 `STEP`
- 导出 `JT / STEP`
- 查询装配树
- 移动组件
- 固定组件
- 读取坐标系、点、面、体、属性

但要区分：

1. `NX Open` 理论支持
2. 这个 skill 是否已经接入对应知识
3. 当前内部 CLI 是否已经真正实现

当前这个 skill 当前已经真正接通的能力是：

- 通过 `NXOpen.Session.GetSession()` 建立真实 `NX Open` 会话访问
- 通过真实 `NX Open` 返回 `doctor` / `session info`
- 通过真实 `NX Open` 打开指定 `PRT`
- 通过真实 journal 通道接收组件移动请求

当前 skill 更适合：

- 环境预检
- 命令骨架统一
- 输入校验
- 真实 `NX Open` 首批命令落地
- 执行链规划

当前边界也必须说清：

- 现在的真实调用链默认是 `run_journal.exe` 拉起的独立 `NX` 会话
- 这证明已经接到官方 `NX Open API`
- 但这还不等于已经附着用户桌面上当前正在操作的那一份交互会话
- 涉及“替用户直接点界面按钮继续操作当前装配”的需求，还需要进一步研究附着现有会话的方案
