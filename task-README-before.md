# 公司文化研究交接

以工作区的 task.md 和用户提供的 AGENTS.md 为准。原始分支 dm13379/sweeper，基线 51b4238。GitHub 未列出关联议题或拉取请求。只提交自有工具、文档、实验数据和获确认的独立模组。原版资源、账户信息与存档留在本地。

四轴按创作、经营、商业、管理排序，负端依次为抄袭、宣传、氪金、加班，正端为原创、品质、买断、自由。用户选择随时可改、影响存量与新增群体、各方向机会大体对等。设计确认前只做研究原型。

## 已确认实现

按 research/results.md 推荐的五档、分层底线、8 周离职和线性来源模型实现。反向半档每周流失 2.5%，完全反向 5%。正式目录 mods/CorporateCulture/files/，入口 main.lua 依次加载 cc_model、cc_core、cc_employee、cc_fans、cc_ui。共享全局 CorporateCulture，以下 C 指该表，均用点调用。

- 核心提供 C.model（原型 API）、C.state() 返回 {axes={0,0,0,0}, fans={八个零}}，C.setAxes(axes)，C.profile(employee)，C.match(employee) 返回接受、冲突轴、得分，C.notify(text) 原生通知，C.labels={{"抄袭","原创"},...}。C.profile 使用 strict=0.1。状态通过 studio 存档，员工事实保存偏好。新局重置，旧档迁移，存量原版声望不凭空归类。
- 员工模块提供 C.weeks(employee) 和 C.employeeWeek()，负责招聘各入口、动力、预警和离职。粉丝模块提供 C.fanWeek()，管理人气、评测、扣减、流失及收益反馈。核心负责 NEW_WEEK 调用两者。各功能模块各自注册其余钩子。
- UI 模块负责游戏内可发现的入口、原生设置和确认、粉丝构成及影响预览、员工和候选人的偏好与冲突说明。界面用中文。所有模块通过 C.state() 获取当前数据，不跨读档缓存。各模块直接协商避免重复挂钩。

## 英文版

用户确认同一 MOD 跟随游戏语言。中文环境保留中文，其余语言显示英文。沿用原存档和玩法，发放一个可安装的压缩包。
