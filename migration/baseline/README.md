# 单机版行为基线

在 Windows 工作区根目录运行以下命令。采集需要原版图形环境、单机工程及其自带 Node.js。输出目录内的同名结果会被覆盖，复测时请另选目录。

```powershell
.\standalone\node.exe migration/baseline/capture.mjs migration/observed --screens
```

`capture.mjs` 将 `standalone/project` 复制到仓库内的临时目录，在副本中装入 `standalone/tools/diff` 的入口、存读档探针和本目录的扩展。它使用 `standalone/runtime/love.exe` 启动，隔离 `APPDATA` 和 `LOCALAPPDATA`，使用空音频驱动，退出后清理副本。无需启动 Godot。

## 配置与动作

Game Dev Studio 1.1.2.3 使用 1280×720 窗口。探针将无参 `os.time()` 固定为 `1609459200`，用该值初始化 `math.randomseed` 和 `love.math.setRandomSeed`，在读档后借款前再次设种。模拟以每帧 1/60 秒推进。不同实现应对照实际随机输入和决策，单靠相同种子无法保证随机序列相同。

1. 更新 360 帧进入菜单，加载示例模组。将时间分别设为 239 和 241，检查跨年日期、财务历史序列化和战役记录。
2. 选择自由模式、地图 1、起始年份选项 1、普通难度。以 400000 开局，扣除营销费 4200，增加合同款 12500，点击确认将公司命名为 Prowfish。
3. 以一倍速调用 `timeline:progress` 120 次。弹窗会暂停模拟。确认弹窗后设零速，存档、修改资金、读档，再借款 50000。以一倍速更新 3400 帧，按出现顺序确认弹窗并记录两次月结。第二个进程使用同一隔离档案，直接读取借款前的存档。
4. 主进程在第三个月继续执行 `extend.lua`，采集质量贡献、价格与规模关系，依次设置 0 至 5 倍速、暂停、恢复，逐帧推进到 1989 年，记录日期事件顺序和弹窗选择。扩展帧号从该段计时开始。

## 结果与判读

三个 JSON 文件均为按执行顺序排列的数组。每行首项为事件名，后续为位置参数，数字与布尔量使用 JSON 原生类型。相同事件可重复，比较时须保留顺序。

- `trace.json` 记录主进程。原段各行对应 `standalone/tools/diff/main.lua` 中的 `record` 参数。扩展段位于 `end` 与 `menu` 之间。例如 `boundary` 依次记录帧号、事件名、模拟时间、日、周、月、年、资金。
- `restart.json` 记录第二进程启动、读取存档、恢复账本和返回菜单。它验证读档时刻的状态，未复演其后的全部操作。
- `platform.json` 先记录首周前的 `platform` 行，包含平台 ID 和用户数。每个 `week` 行给出厂商处理周事件时的时间、总用户数和未分配用户数。随后各 `manufacturer` 行给出厂商 ID、用户规模、广告冷却截止时间和最近平台 ID，空串表示无平台。`platform.lua` 仅在厂商事件处理函数的环境中记录直接随机调用。`roll`、`boost`、`duration` 各含下限、上限和原始抽样值，分别表示广告触发、取整前的倍率和持续天数。未满足条件的厂商可能没有抽样，不能按厂商行号直接配对。

历史逐行比对只覆盖 `baseline.txt` 中的原段、返回菜单与结束标记，以及重启所对应的子序列。扩展和平台轨迹是新观测，采集成功不代表 Godot 行为已经一致。

可省略 `--screens`。启用时第三进程使用独立档案，采集第 360 帧的 `menu.png`、命名前的 `naming.png` 和确认命名后的 `office.png`。命名前额外更新一帧以初始化照明，后两次截图均重新绘制。该进程只比对至 `studio` 即退出，不参与主轨迹，截图不代表后续经营帧或完整交互覆盖。

## 研究与平台随机输入

员工购买工位、布灯、研究和技能增长的实测协议见 [研究轨迹](research.md)。同一种子并不保证所有系统抽样一致。两轮扩展采集在第 100 天第 46 款虚拟游戏的评分、题材和类型出现差异，次日 PC 吸引力为 259 和 252，第 105 天平台总用户数为 203120 和 203118。随机序列首次分歧的底层原因仍待查明。请在新目录采集，比较两端使用同一份随机输入时的业务结果。

- “platform-input.json” 每行为 [时间, 评分, 题材, 类型, 平台 ID 数组]。从 mode:begin 前开始观察，包含初始化，按 addPlatformToList 调用顺序保留重复项。
- “platform-daily.json” 每行为 [时间, 平台 ID, baseGameAttractiveness, totalPlatformAttractiveness[id], attractiveness, marketShare]。采集点在 updateAttractiveness 后、份额结算前。
