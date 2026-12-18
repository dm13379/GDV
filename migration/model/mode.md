# 游戏模式与任务判定

以下是单机工程的静态契约。路径以 `standalone/project/game/` 为基准，前缀 E 表示 `standalone/editable/game/` 下的可编辑源。金额为模式原始配置，未套用难度或后续剧情修改。除自由模式开局外，本文没有运行证据。菜单可见、目标可触发、实际通关须分别验收。

## 开局入口

`globalconfig.lua:7` 关闭调试。由 `../load_game.lua:81` 载入的 `gametypes/gametypes.lua:391–420,451–467` 在继承前把未指定的 invisible 置为 false。故 E `gametypes/standard.lua:6` 隐藏自身，子模式仍进入排序列表。`storytest.lua:3` 及控制台开发版受调试开关限制。`game.lua:1682` 为排序列表逐项创建选择控件。下表按权重排列，输入均为选择同名模式，模式文件在 `gametypes/` 下，任务文件在 E `objectives/` 下。

|模式 ID|地图、起点与资金|关键操作与预期结果|任务源码|
|---|---|---|---|
|tutorial_construction|tutorial，80 日，200 万|确认名称并关闭弹窗，打开地产、进入扩建、切换模式、选物品，镜头到位后购买办公楼并退出扩建|tutorial/tutorial_construction.lua:16–311|
|tutorial_employees|tutorial，80 日，100 万|显示员工按钮、打开招聘界面、清空弹窗，再打开员工交互菜单和信息面板|tutorial/tutorial_employees.lua:33–222|
|tutorial_projects|tutorial，80 日，200 万|项目完成后重新打开交互菜单，经发行预检、发行、打开并关闭评测，等待弹窗清空|tutorial/tutorial_projects.lua:211–367|
|story_mode|story_mode，80.001 日，10 万|按下节八项目标推进，保留初始时间的小数差异|story_mode/objectives.lua:7 起|
|scenario_back_in_the_game|back_in_the_game，1993 年 5 月，75 万|20 年内完成开场对话、清空窗口、达到 60000 声誉及 60 名员工。两条主序列均要结束|scenarios/back_in_the_game.lua:5–66，模式文件 95–97|
|scenario_pay_denbts|pay_denbts，1995 年 5 月，80 万|20 年内累计符合条件的正收入 5000 万，再完成对话及窗口序列。保留源 ID 拼写|scenarios/pay_denbts.lua:7–51，模式文件 13–19|
|scenario_ravioli_and_pepperoni|ravioli_and_pepperoni，1995 年 5 月，35 万|主序列等待 rival ID ravioli_and_pepperoni_1 消失。声誉 4000、8000、15000、22000、30000 触发同事加入支线。模式字段 moneyToPayOff 不参与此目标|scenarios/ravioli_and_pepperoni.lua:7–111|
|scenario_console_domination|console_domination，1989 年 3 月，1000 万|先走主机引导，第二目标才按 30 年计时，要求平台正收入累计 2 亿|scenarios/console_domination.lua:8,303–335，模式文件 85–86|
|scenario_developer_commentary|back_in_the_game，2001 年 5 月，500 万|专题事件触发解说，如打开评测或广告界面，窗口清空后进入对应对话，另有结尾目标|scenarios/dev_commentary.lua:8,460–559|
|freeplay|玩家配置|地图和年份都已选才能开始。无战役目标。开局后允许退休|E gametypes/freeplay.lua:37–230,243–259,405–423|

自由模式可选基准年、1995、2000、2005、2010 年的 1 月。按上表剧情、重返、偿债、竞争、主机五张地图的顺序，基准资金为 40、40、50、20、100 万，乘 0.25、0.5、0.75、1、1.1 或 1.2，默认第 4 项。关闭初始员工选项会跳过地图员工配置。`standalone/reports/behavior-project.json` 的 `world|freeplay|400000|0` 只证明该次自由模式初始金额和时间。模式自身对 60 岁的月事件分支为空，不能据此推导自动强制结局。

## 剧情与结算

`gametypes/story_mode.lua:9–18` 指定以下顺序。行号对应 E `objectives/story_mode/objectives.lua`。时间限制从各目标开始算起，游戏一年 240 日，一月 20 日。

|目标|主要判定与必经动作|期限|
|---|---|---|
|getting_started，7|完成起步引导和房间类型要求|无该限时器|
|vroom_vroom，101|按序响应引擎引导事件与对话|120 日|
|the_journey，215|完成游戏项目，首次项目人气奖励 20000，继续经过发行相关事件和对话|720 日|
|on_my_own，502|主序列累计收入 80 万，另有下架相关支线|960 日|
|climbing_the_ladder，615|收入 50 万和员工数达到 15 分属两条必需序列|720 日|
|a_formidable_reputation，683|对话与声誉 20000 均需完成，差评对话为支线|无该限时器|
|first_contact_1，741|完成指定对话及后续事件|无该限时器|
|an_eye_for_an_eye，773|按事件序列处理竞争，含两次挖角任务，数量分别为 1 和 2|无该限时器|

## 差分判据

以下判据比较相同输入下的状态、顺序及次数，离散值须完全一致。源代码能说明处理顺序，仍须在同周完成与超时、读档补发等边界采集真实轨迹。

|初始状态与输入|预期转换和观察点|依据|
|---|---|---|
|收入任务刚开始，依次注入静默正资金、支出、非静默正资金|从零起，只累加最后一笔。累计值达到或超过目标即完成。平台收入任务单独监听玩家平台的正变化|objectives/tasks/get_funds_task.lua:7–39，get_platform_funds_task.lua:7–13|
|人数任务创建或玩家公司人数变化|检查 studio:getEmployees() 数量，大于等于阈值就置完成。随后人数下降不会在此处撤销完成|objectives/tasks/have_employees_task.lua:7–28|
|并行目标接收事件|向每条未完成序列分发，同一事件可推进多条。只检查 mainSequences 指定的序列是否全部完成|objectives/tasks/multiple_sequences_task.lua:62–78|
|限时目标已启动，事件落在期限前、恰好到期或之后|先执行任务处理，再调用仍启用的失败处理。只在 NEW_WEEK 检查当前时间 ≥ 开始时间 + 限期。失败移除目标，有失败对话则优先进入对话，否则按 gameOverOnFail 判断是否结束游戏|objectives/objective.lua:115–127，objectives/fail_states/time_limit.lua:14–38|
|目标执行中保存并重载|恢复目标 ID 关联配置、奖励标志、起止时间、子任务和失败状态。继续时要比较剩余时间及重复领奖情况|objectives/objective.lua:180 起|
|重返模式领取目标|领取列表最后一项时弹出统计并记录战役完成|gametypes/scenario_back_in_the_game.lua:170–175|
|有当月定时事件和普通待处理事件，进入新周或新年|先检查当前年月队列再检查普通队列。默认按年月换算的时间比较，早于目标日期不可激活。加载走 canActivateLoad。激活后仅在 validateEvent 通过时移除。有激活则通知工作室|scheduled_events/scheduled_events.lua:12–13,54–77,201–272|
|定时解锁子类达到触发条件|先执行父激活，再把 unlockID 设为可用，用相同 ID 校验。存读档保留 available 表，移除时清空|scheduled_events/timed_unlock.lua:4–18，unlocks.lua:6–30|

尚缺逐模式真实开局、完整对话分支、教程输入限制、失败后续、跨进程任务恢复及 Godot 对照结果。上表列出关键触发点，不能作为全部对话与全部操作已覆盖的证明。
