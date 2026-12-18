# 游戏宣传迁移契约

直接依据为 standalone/editable/game/game/advertisement.lua、standalone/project/game/game/project.lua 与 standalone/project/game/gui/confirm_mass_advert_button.lua。本表只记录静态推导，未经跨实现验证。

| 玩家操作与触发器 | 可观测结果 | 原始依据 | 对应实现 |
|---|---|---|---|
| 选择营销渠道、预算和轮次，确认时余额足够 | 每个渠道先向下取整成本再求和乘轮次。开始后调用方扣营销费并增加项目成本 | confirm_mass_advert_button.lua 的 updateTotalCost 和 onClick | ads.gd 的 quote、start |
| 从投放日起每过 min(5, floor(20 / 渠道数)) 日处理一次 | 从本轮尚未投放的渠道随机抽取一个。熟悉度至少 0.8 的营销专员提高 20%，项目完成度低于 40% 减少 30%。人气上限按平台拥有者减整个活动累计收益计算 | advertisement.lua 的 campaign:handleEvent 和各渠道 perform | ads.gd 的 advance_day、_perform |
| 最后一轮投完 | 以 25% 加每种渠道 10 个百分点的概率揭示一种未知渠道效果。中止时不揭示，费用不退 | campaign:finishCampaign、abort | ads.gd 的 _perform、cancel |
| 发布截图，五天后按发布时评分评价 | 评分低于 5 扣人气，超过 5 获人气。重复次数降低效果，40 日内再次获益按间隔缩减 | screenshots:onSelected、_evaluate、evaluate | ads.gd 的 post_screenshots、_evaluate |
| 发布后获得人气，或发布前每天推进 | 发布后按评分缩放。长期人气和即时人气各自根据声望递减。发行前每日先耗尽热度缓冲，再按递增速度扣即时人气 | project.lua 的 increasePopularity 和 NEW_DAY | ads/popularity.gd |
| 选择论坛、实况主、媒体 | 论坛曝光、实况视频、采访及贿赂各自保留独立状态 | advertisement.lua 的 shill、letsPlays、invite、bribe | ads/shilling.gd、ads/lets_play.gd、ads/press.gd |

原版 increasePopularity 在 addReputation 为数字时分支为空，实际只以参数判断是否加声望，再用默认系数 0.02，单渠道最多 400。若有发行商或委托方，系数再乘 0.1。调试时可用声望接近 20000 的公司识别错误的连续缩放。CGI 预告片的前作评分恰为 5 或 7 时原公式乘以零。

所有涉及随机选择的行为仍须以独立输入复核。原版按项目活动加入顺序执行广告，新实现按营销类别执行，同日多活动的随机消耗和声望变化可能不同。
