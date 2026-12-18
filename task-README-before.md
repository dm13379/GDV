# 公司文化研究交接

以工作区的 task.md 和用户提供的 AGENTS.md 为准。原始分支 dm13379/sweeper，基线 51b4238。GitHub 未列出关联议题或拉取请求。只提交自有工具、文档、实验数据和获确认的独立模组。原版资源、账户信息与存档留在本地。

四轴按创作、经营、商业、管理排序，负端依次为抄袭、宣传、氪金、加班，正端为原创、品质、买断、自由。用户选择随时可改、影响存量与新增群体、各方向机会大体对等。设计确认前只做研究原型。

## 已确认实现

按 research/results.md 推荐的五档、分层底线、8 周离职和线性来源模型实现。反向半档每周流失 2.5%，完全反向 5%。正式目录 mods/CorporateCulture/files/，入口 main.lua 依次加载 cc_model、cc_core、cc_employee、cc_fans、cc_ui、cc_people_ui。共享全局 CorporateCulture，以下 C 指该表，均用点调用。

- 核心提供 C.model（原型 API）、C.state() 返回当前四轴和八组粉丝余额，C.setAxes(axes) 更新四轴，C.profile(employee) 使用 strict=0.1 生成并保存员工偏好，C.match(employee) 返回接受、冲突轴、得分。C.notify(text) 发送不入档的原生通知。studio 保存公司状态，员工事实保存偏好。新局和首次启用模组的旧档各项从零开始，存量原版声望不凭空归类。
- 员工模块提供 C.weeks(employee) 和 C.employeeWeek()，负责招聘各入口、动力、预警和离职。粉丝模块提供 C.fanWeek()，管理人气、评测、扣减、流失及收益反馈。核心负责 NEW_WEEK 调用两者。各功能模块各自注册其余钩子。
- cc_ui 负责顶部声望栏入口、原生设置和确认、粉丝构成及影响预览。cc_people_ui 显示员工和候选人的偏好与冲突说明。所有模块通过 C.state() 获取当前数据，不跨读档缓存。各模块直接协商避免重复挂钩。

## 双语版

界面和通知统一使用 `C.text(en, zh)`。当 `translation.currentLanguage == "cn"` 时显示中文，其余语言显示英文。`C.dimension(axis)` 返回维度名，`C.label(axis, side)` 返回负端（1）或正端（2）的名称，`C.choice(axis, value)` 返回五档选项名。沿用原存档、玩法和安装目录，发放一个可安装的压缩包。
