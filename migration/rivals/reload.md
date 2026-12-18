# 竞争公司项目进度与读档

**原版实测**。自由模式首批竞争项目开始后，在第 0.0125 天比较同一基线的[继续运行](../baseline/team-continuous.json)和[存档后恢复](../baseline/team-reload.json)。竞争公司 2 的项目 6 在两次采集中均面向 PC 与 Agari，规模 4，总工量 21424。公司初始 41 人，首阶段 6 人接到任务。

| 观测量 | 继续运行 | 存档后恢复 |
| --- | ---: | ---: |
| 图形团队有效增益 | 9.859801 | -5.3925 |
| 构思团队有效增益 | 8.526353 | -8.385 |
| 第一天员工 73 的美术风格完成量 | 32 | 2 |
| 第 50 天项目已完成工量 | 12448 | 200 |
| 首发日 | 100 | 至第 250 天仍未发行 |

以上为一次实际采集，后续随机结果可能变化。第 50 天取完整轨迹中的周记录。竞争公司 1 在连续轨迹第 140 天首发。修改验证脚本时应保留两组输入及差分，不能用连续轨迹替换读档验收。

## 首次分歧

原版源码路径均相对 `standalone/`。同名文件以 `editable/` 为准。

1. `project/game/rival_game_companies/rival_game_company.lua:3445` 先调用 `team:postLoad()`，之后才逐人调用 `developer:postLoad()`。
2. `project/game/team.lua:436,1476` 按员工可用状态累加团队增益。采集的 `load_team/built` 记录显示，41 人仍在加载，可用人数为 0。构思技能总增益 18.32，空闲增益 0。
3. 同一轮 `team:setProject` 按主技能和技能等级分配任务。`team.lua:448,475,795` 从空闲增益中减去 6 名忙碌员工的贡献。`assigned` 记录中，构思增益变成 -8.385，恰等于正常空闲值 9.935 减全员值 18.32。图形增益同样从 0 降至 -5.3925。
4. `editable/game/developer/developer.lua:990,5354` 设置员工可用，`team.lua:370` 重新分配任务，没有重建空闲增益。`available` 记录确认 41 人均恢复可用，负值仍然存在。
5. `project/game/project/project_task.lua:515` 处理多人任务时将团队增益加到个人效率上。`rival_game_company.lua:1014` 每天给出 2 个时间单位。员工 73 在读档后首日得到 `2 × (5.99596891422405 - 5.3925) ≈ 1.20694` 个进度单位。首点剩余时间为零，因此完成 2 点，下一点剩余约 0.79306。构思任务的个人效率不足以抵消负值，进度停滞。

## 原生实现与未解决差异

`godot/sim/market/rivals/projects.gd` 按岗位及技能分配任务，依据空闲同事的技能计算协作增益，超过 7 的部分按原版 `team:getRealDevSpeedBoost` 衰减。新存档保留分配结果和熟悉度，载入时不改变团队贡献。这项设计遵循任务书关于新存档恢复后行为连续的要求。原版重载导致的负增益仍属公开差异，尚未获得用户接受。

`diff9.log` 中原生版第 96 天 PC 吸引力为 116.838886，原版读档路径为 100。第 100 天公司 2 已无在研项目，原版读档路径仍有项目。连续运行的原版在第 100 天首发，原生版第 95 天已有发售迹象。即使排除重载问题，也尚未证明随机选题、人员生成、技能训练和发行时点一致。该差分仍未通过。

## 重跑

在仓库根分别运行两条命令。探针在隔离副本中执行。输出的 `rival-projects.json` 保留每周进度与任务明细，`team-*.json` 提取团队增益、读档阶段、首日员工状态和发行记录。

```powershell
node migration/baseline/capture.mjs .godot-tools/verify/team-reload --projects
node migration/baseline/capture.mjs .godot-tools/verify/team-continuous --continuous
```