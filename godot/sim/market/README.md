# 市场、平台与销售

本文按静态源码整理。原版路径以 `standalone/project/game/` 为基准，标有 `editable/` 的路径相对于 `standalone/`。下列机制尚未逐项完成双端行为验证。

## 调用顺序与状态归属

会话通过 [market.gd](../market.gd) 管理市场。新局调用 `reset(year, month, rng, advertising, map_id, config)`，配置决定销量倍率、初始用户数、趋势开关和平台随机化。绝对时间从 1988 年起算，每周 5 天，每月 20 天，每年 240 天。

1. 研发期间，`drafts` 按整数项目 ID 引用研发数据。发行时调用 `release(game)`，移除草稿并创建 `products[id]`。项目提供平台列表、类型、主题、受众、定价、规模、发行日、人气及评分。网游还提供复杂度、吸引力、内容、月费和功能列表。网游订阅和销售通知使用字符串 ID。
2. `on_day` 更新绝对时间，依次推进平台、竞争公司、网游日期、广告和媒体评论。声望下限为 0，口碑限制在 1 至 1000。玩家看到的首次平台推广和趋势弹窗经 `popup_requested` 交给会话。
3. `on_week` 先处理媒体宣传，再按项目结算在售游戏、网游新增订阅和评论争议，最后处理网游周事件及竞争公司。财务通过 `income(amount, category)` 接收带正负号的变动。`sale(project_id, money, copies)` 通知业务模块处理销售和合约，核账时须排除重复入账。
4. `on_month` 汇集在售玩家作品和竞品，更新趋势、竞争公司和网游账单。随机选择使用调用方传入的 `RandomNumberGenerator`。比较两个实现时需记录各次选择及范围，不能仅比较种子。
5. `snapshot()` 保存时间、声望、口碑、销量倍率、每款产品和各市场子系统。恢复时 `restore(data)` 重新连接信号并逐个还原产品，不再执行发行登记。市场快照不含草稿，研发方须重新关联未发行项目。恢复后应对照下一周销量、广告剩余轮次、订阅续费和平台购买力。

## 行为与原版依据

| 操作或触发 | 应观察的状态 | 目标实现与原版依据 |
|---|---|---|
| 日历推进，厂商推广，购买许可或自研主机上市 | `active` 记录当前平台和用户，`licenses` 记录许可。销售调用 `record_sales` 消耗购买力，`register_game` 登记题材与类型供后续饱和度计算。自研主机经 `register_platform`、`release_platform` 和 `discontinue_platform` 转换状态 | [platforms.gd](platforms.gd)、[自研平台](platforms/player.gd) 对应 `platform/platform_share.lua`、`platform/platform.lua`、`platform/player_platform.lua`、`editable/game/platform/platform_manufacturers.lua` |
| 投放广告、发布截图或接受采访 | 推广改变即时人气、长期人气和声望。下架时取消在途宣传 | [宣传契约](ads/README.md) 对应 `editable/game/game/advertisement.lua` |
| 发行后跨周 | `Sales.setup` 锁定平台分成及定价影响。周销量受评分、宣传、声望、趋势、受众、平台购买力、市场饱和度和未购买人数影响。盗版从潜在销量中扣除。每个平台独立计算扣除平台分成后再乘 0.8 的收入并取整 | [sales.gd](sales.gd) 对应 `game/project.lua` 的 `handleTimelineChange`、`generateSales`、`calculatePiracyValue`、`getSaleRevenue` 和 `game/audience.lua` |
| 多版本共同销售 | 各版按比例向上取整分配份数。已预付的生产成本不重复扣除。原版用各版调整后价格的算术平均值计算收入，不按各版销量加权 | `game/project.lua` 的 `calculateEditionPurchasePercentages` 和 `editable/game/game/game_editions.lua` 的 `modulatePrice` |
| 连续 10 周销量不超过首周的 2.5% 或不超过 5 份 | 无广告的普通游戏下架，清空即时人气。网游不触发该规则。重新上架后重置首周基数，阈值为 12.5% | `Sales.on_week`、`return_to_market` 对应 `game/project.lua` 的 `canGenerateSales`、`onRanOutMarketTime`、`returnToMarket` |
| 月初趋势变化 | 每种类别最多两个趋势。优先尝试主题，再尝试类型。每次符合条件的抽取概率为 30%，持续 15 至 36 个月。首次触发弹窗。评分高于 7 才获加成，满分每项增加 25%，两项相乘 | [trends.gd](trends.gd) 对应 `trends.lua` 的 `attemptStartTrend`、`getContribution` |
| 竞争公司经营、雇员谈判、诽谤和收购 | `companies` 保存资金、关系、员工和项目。周更新使用玩家声望与趋势，月更新处理关系恢复和员工支出。竞品登记传 `player=false`。交互由 `schedule`、`sue`、`offer`、`negotiate`、`buyout` 处理，并由 `event` 报告结果 | [rivals.gd](rivals.gd) 及其子目录对应 `rival_game_companies/rival_game_company.lua`、`rival_game_companies/rival_game_companies.lua`、`editable/game/rival_game_companies/rivals.lua` 与 `slander_types.lua` |
| 租服务器、网游发售、调整月费、停服 | `rental` 首次租服务器先提示。购买增加订户，周更新处理过载及满意度。月初按续费前负载计算成本，再按续费后人数与月费的 80% 计算收入。停服声望损失最多为当前声望的 90% | [mmo.gd](mmo.gd) 对应 `server_renting.lua`、`editable/game/logic_pieces/mmo_subscriptions_logic_piece.lua` 与 `game/project.lua` |

## 已知差异和待验证边界

- 原版 `game/project.lua` 第 5973 行直接判断方法对象 `self.canPirate`，未调用方法。销售保留了这一行为。即使项目声明不可盗版，延迟结束且平台允许盗版时仍可能扣减销量。
- 原版在周事件后收到 `NEW_TIMELINE` 时结算，当前实现在市场周回调内结算。周末同时跨月或跨年时，需要对照趋势变动、评论发布、平台份额和销售入账顺序。
- 扩展包受限于本体销量。原版扩展包在平台用户上限产生小数时可能保留非整数份数，当前实现将份数取整。合约分账由业务模块负责，须分别核对平台收入、公司实收和委托方份额。
- 版本分配依赖发行方提供 `editions`，每版含 `price`、`value`、`desire` 和 `produce_cost`。还需核对预付成本、DRM 延迟、扩展包销量、竞品决策及广告随机消耗。静态公式映射不能证明相应界面、存读档和长期经营过程已经等价。
