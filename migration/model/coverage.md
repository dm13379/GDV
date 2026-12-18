# 原版行为与 Godot 实现对照

**全部条目待验。** 表中给出代码入口、可用单机证据及尚需检查的结果。文件存在只定位实现，不代表功能完整、玩家可以操作或两端结果一致。原生路径相对 `godot/`，模拟脚本省略 `sim/` 和 `.gd`。原版路径按[调查说明](README.md)解析。各领域写入入口见[架构说明](../../godot/ARCHITECTURE.md)。

## 证据来源

|代号|独立输入与预期|原生观察入口|
|---|---|---|
|A|[自由模式轨迹](../baseline/trace.json)和[重启记录](../baseline/restart.json)。历史 C01–C06 只说明原有回放范围|[跨进程回放](../../godot/verification/replay.gd)及[差分规则](../diff/comparison.md)|
|B|[破产轨迹](../finance/trace.json)|[破产场景](../../godot/verification/bankruptcy_probe.gd)|
|C|[平台输入](../baseline/platform-input.json)、[平台状态](../baseline/platform.json)、[逐日数据](../baseline/platform-daily.json)|回放的每日平台记录与同一时间重复计算记录分开比对|
|D|[研究场景](../baseline/research.md)及 A 中同批次的研究和练习输入|[研发场景](../../godot/verification/development_probe.gd)|
|E|[主菜单](../baseline/menu.png)、[命名](../baseline/naming.png)、[办公室](../baseline/office.png)|主场景 `ui/main.tscn`，需另采同尺寸画面与实际输入|

下表的“静态”指本表仅关联了源码或数据，缺少相应的独立动态对照。带代号的行也只对其中一部分行为有原版证据。[差分工具](../diff/README.md)描述运行方式与输出。贷款利率负对照应在第二次跨月暴露偏差。只看到回放结束标志不能判定通过。

## 开局、时间、财务和存档

|原版契约|原生位置|证据与未闭合条件|
|---|---|---|
|[模式入口](mode.md)、C02 地图、年代、难度及初始公司|session、campaign/modes、ui/menu|A、E。其余模式的初始员工、地图、难度倍率与随机化组合待比|
|C04 命名、首日平台提示暂停、确认后恢复|session、ui/main、ui/events、ui/hud|A、E。需比较实际键入、焦点、弹窗堆叠与倍速恢复|
|C01、C06 和 timeline.lua 的日周月年顺序|calendar、session|A。核对边界子步与中断后公司更新次数，区分直接设时和自然跨年|
|C03、C06 分类入账、免首月、贷款利息|finance、session、ui/business|A。直接扣款不能证明广告结算或合同分成，另查利率负对照|
|studio.lua 月薪、设施费、服务器费、余额与破产月数|finance、staff、office、market/mmo、session|B。需区分零余额与负余额，正余额逐月减计，核对首负提醒、离职和破产触发|
|C05 预览与恢复、game.lua 存档组件和 autosave.lua|save_file、session、ui/save_history|A。需对比连续运行与另进程恢复后全状态，另验自动存档、预览图及战役中途恢复|

## 办公室与员工

|原版契约|原生位置|证据与未闭合条件|
|---|---|---|
|[地图数据](../maps/README.md)、[工位与空间](people.md)|office、office/maps、office/building、office/rooms、office/catalog、ui/office_view|D、E。购买工位和灯之外，需核对跨层、拆建、碰撞、房间与费用|
|[移动及可达性](people.md)、路径失效事件|office/navigation、office/drive、ui/office/avatar|D。需对照可达路线、占用、到达后的动作、改建后的寻路失效|
|[招聘与入职](people.md)、员工分配|staff/recruitment、staff/management、staff/employee、ui/job_listings、ui/staff|静态。候选人、薪酬、工位、入队与离职后的关联状态待比|
|[技能经验、工作和研究](people.md)|staff、staff/employee、development/work、development/research|D。需核对经验恰到门槛、效率、解锁帧与多人协作|
|studio.lua 活动日期、员工交谈与反馈|staff/activities、staff/dialogue、ui/staff|静态。比较活动日期严格越界、参与者状态、费用与对话选择|

## 研发、发行与市场

|原版契约|原生位置|证据与未闭合条件|
|---|---|---|
|engine_licensing.lua 估价、授权与玩家出售|development/engines、development/engines/licensing、ui/projects|静态。需比较功能成本、免费路径、抽样价格及月度购买决策|
|game/project.lua 设计、分工、测试、版本与发行顺序|development、development/catalog、development/progress、development/testing、development/editions、development/release、ui/projects、ui/editions|D 只关联部分前置操作。完整研发、缺陷、补丁、版本和发行后状态待比|
|[评测、潮流与销售](market.md)|development/reviews、market、market/trends、market/sales|A 涉及趋势提示。评测标准、销量分摊、分成、声望、退市与趋势概率待比|
|[竞争项目选择](market.md)、雇员与诽谤|market/rivals、market/rivals/projects、market/rivals/staff、market/rivals/slander、ui/rivals|静态。需对齐可选集合、抽样、对手资金和玩家反馈|
|[平台市场与玩家主机](market.md)|market/platforms、market/platforms/player、market/platforms/player/parts、ui/platforms|C。需定位同一时刻吸引力重算差异，另验主机设计、成本、上市与停产|
|[在线游戏服务](market.md)、订阅费确认与服务器结算|market/mmo、market/mmo_dialogue、development/release、ui/business|静态。订阅流失、客服、服务器容量、续费与关闭后账单待比|
|[宣传渠道、截图、采访和视频](../../godot/sim/market/ads/README.md)|market/ads、market/ads/press、market/ads/press/interview、market/ads/lets_play、market/ads/shilling、ui/advertising|静态。C03 只记账。需比较渠道报价、剩余轮次、热度、曝光及采访分支|
|contractor.lua 接单、取消、发行商和分成|business、business/contracts、ui/business|静态。比较违约损失与分账，确保同笔销售只结算一次|
|game_conventions.lua、game_awards.lua 报名、参展和评奖|business/expo、business/awards、ui/business|静态。参展员工离职、撤展、报名月、获奖与声望待比|

## 战役、内容和交互

|原版契约|原生位置|证据与未闭合条件|
|---|---|---|
|[剧情、教程和限时失败](mode.md)|campaign、campaign/objectives、campaign/dialogue、ui/tutorial_guidance、ui/events|静态。逐模式对比任务先后、分支、收入判定、期限与结局|
|[定时解锁与事件](mode.md)、随机事件|campaign/events、campaign/events/calendar_data、campaign/events/incidents|静态。检查触发日期、去重、选择结果和跨存档续行|
|input.lua 窗口消费、镜头及编辑器操作|ui/main、ui/office_view、ui/editor、ui/prefab|E。截图无法证明鼠标命中、快捷键、滚轮与编辑器读写|
|weather.lua、music_playback.lua、角色及场景渲染|office/weather、office/lighting、ui/office/rain、ui/office/atlas、ui/office/avatar、ui/main|E。音乐切换与混音的具体对应入口未确认，天气、光照、动画及音画同步待比|
|[本地化内容](../localization/README.md)、配置与偏好|ui/localization、ui/preferences、ui/settings、ui/theme|静态。需逐语言检查动态占位符、字体和换行，重启核对用户设置|

独立导入、调试、导出、脱离历史目录运行及长时间稳定性需要单独的环境与运行记录。上述任何一个单局轨迹都不能覆盖这些条件。
