# 原版粉丝、声望与存档

依据工作区 game_dev_studio.exe 内 LuaJIT 字节码，使用同目录 asm.mjs 的 decode 读取函数、指令与调试行号。以下行号指原版函数起始行。此处记录静态调查，运行结果以对照实验为准。

## 粉丝与声望的关系

在原版公司存档和粉丝事件中没有发现独立粉丝人数。localization/chinese_keys.lua 的 REPUTATION_DISPLAY 显示「声望：REPUTATION」，HUD_REPUTATION_DESC_2 说明「每一点声望都是你发售游戏时的潜在销量。」game/random_events 下的 fans_visit_the_office.lua 第 11 行和 fan_wants_to_work.lua 第 25 行都用 getReputation 检查事件门槛。因此可以用文化群体解释部分声望的来源，但一声望点等于一名粉丝属于 MOD 的设计假设。

| 原版路径 | 影响 |
| --- | --- |
| game/game/project.lua 的 generateSales 5900 | 读取公司声望并乘以 REPUTATION_SALE_MULTIPLIER，参与销量计算。其他影响还包括盗版、宣传和评测增益。 |
| game/employee_circulation.lua 的 getAcceptChance 461 | 声望通过 ACCEPT_CHANCE_INCREASE_PER_REPUTATION 提高接受概率。 |
| game/developer/developer.lua 的 setEmployer 3644、canLeaveDueToLowReputation 1690 | 记录入职时声望，之后比较绝对及相对降幅。文化造成的声望下降也可能引发原版离职。 |
| game/contract_work/contractor.lua 的 evaluateGamePublishingRisk 645、game/game_conventions/game_conventions.lua 的 attractPeople 774 | 影响发行商决策、展会人流。 |
| game/objectives/tasks/reach_reputation_task.lua 的 handleEvent 14 | 声望事件触发目标判断。先给足额再扣差额可能提前解锁目标。 |

## 增减与反馈

game/studio/studio.lua 的 increaseReputation 3477 和 decreaseReputation 3486 分别加、减传入数值，下限为零。两者都调用 events:fire(studio.EVENTS.REPUTATION_CHANGED, amount, self)，参数保留调用者传入的符号。单看事件参数无法区分增减，超额扣减时也无法得出真实损失。setReputation 3472 则发出 REPUTATION_SET。game/gui/hud/main_hud.lua 第 1120 行处理两个事件，1197 行读取实际总额。

- game/game/project.lua 的 increasePopularity 3509 向 owner 增加声望，末尾返回声望增量和人气增量。广告、试玩版、采访等接收双返回。若转换实际声望，第一返回值也应同步，第二项和原版提前返回分支应保留。
- 同文件的 addReviewRatingReputation 6993 按评分等计算后向 owner 增加声望。对手也有自己的公司对象，文化选择只应作用于玩家。
- evaluateEditions 935 使用内部计算值生成 GAME_EDITION_REP_GAIN 文案。game/game/advertisement.lua 的 performDamageControl 257 报告挽回的声望。仅在公司层统一缩放会使这些反馈和实际入账不一致。合同提前奖、采访、游戏奖项和自研平台还会直接增加声望。
- 原版损失包括 loseReputationHypeCounter 1575 的过度宣传、studio 的 handleEvent 3562 的周期损耗和差评、微交易、停服、主机停产以及诽谤等。保留原版损失，按真实扣减量分摊，避免重复扣除。

## 持久化与建议

studio:save() 第 4194 行保存 reputation，studio:load(data) 第 4341 行通过 setReputation 恢复。初始化和部分场景也会直接设置声望。应将文化及粉丝分组另存到公司数据，并在加载时区分已有声望和新增长。不能把读档当作收获粉丝。

建议优先在玩家游戏的人气和评测转化中做匹配，按净额一次入账。保留合同、公关等非产品收益。若按老粉丝偏好扣减声望，单列文化流失和原版流失，限制扣减不超过实际可归因余额，避免损及从未归类的旧档声望。若变更口径，需相应检查上表中的招聘、销量和目标判断。

## 受众来源可用字段

gameProject:addReviewRatingReputation(reviewRating, multiplier) 可读 self.realRating 和 review.maxRating。项目也提供 getRealRating() 第 6516 行、getAudience() 第 3175 行、getPrice() 第 3194 行。宣传带来人气时项目可能仍在开发，不能预设已有评分。

game/gui/inapps_display_frame.lua 第 36 行用 project:getLogicPiece("microtransactions_logic_piece") 获取内购逻辑。game/game/tasktypes_microtransactions.lua 中 onFinish 调用 addPendingLogicPiece，verifyLogicPiece 才会创建和添加逻辑。未查到该对象不能直接推导为买断，项目还可能尚未完成或采用订阅。原版提供的是渠道、评分和项目特征，未找到四轴偏好比例。实验应明确标注受众分布假设并比较不同分布。
