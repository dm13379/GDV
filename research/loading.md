# 本地加载与游戏对照实验

发行版 1.1.2.3 的 `game_dev_studio.exe` 内含 LÖVE 资源包和 LuaJIT 字节码。`main.lua` 先加载引擎和游戏，`load_game.lua` 调用本地模组加载器，随后 `game.onStarted` 处理启动。根据 `engine/extrafilesystem.lua` 的 `loadMods`、`loadLocalMod` 及随附的 `mods/README.txt`，每个独立模组必须有 `mods/<名称>/files/main.lua`。发行模式从工作目录定位模组，开发模式依据资源目录。加载器统计已加载和失败目录。

`game/steam.lua` 的加载函数给路径追加 `.lua`，在模组环境编译并返回执行结果。可用 `local model = require("model")` 加载同一模组里的文件。`game/steam_envinit.lua` 暴露原版对象与部分标准库，包含 `game`、`studio`、`gameProject` 和 `employeeCirculation`。模组应保存并调用原始方法，避免依赖未导出的全局对象。实验记录、启动和退出由模组外的测试入口负责。

## 复现

在仓库根目录的交互式 Windows 桌面使用 PowerShell 7，需安装 x86 Visual C++ 运行库。

```powershell
pwsh -File research/runtime/run.ps1
```

脚本沿用仓库 `mcl/prowfish` 分支的 `tools/run.ps1`、`tools/offline/diff` 启动与读档方法。优先从该分支提取 LÖVE 0.10.2 的 Windows 32 位启动器，缺少分支时下载并校验官方发布包。使用游戏随附 DLL，排除架构不符的 `vcruntime140.dll`。每次在忽略提交的 `research/runtime/lab` 下解包一份原版，使用独立工作目录、APPDATA、LOCALAPPDATA 和 LÖVE 存档标识。副本中的入口委托给原始配置和游戏入口，驱动帧循环。模组按原生目录加载。实验不需要 Steam，不覆盖安装文件或个人存档。每次留下独立副本和日志，确认不再需要时可删除整个 lab 目录。

## 对照边界

实测该启动组合的 `RELEASE` 为真。加载器先列举虚拟目录 `game_dev_studio/mods/`，再读取工作目录 `mods/` 下的文件。实验在隔离副本额外创建同名空目录供列举，原生加载器自动加载一个 MOD。启动入口只有在定义了 `love.load` 时才调用它。读档核对主轴和下列偏好字段，招聘结算同时核对原求职者对象是否进入员工列表。

- 自由模式第一张地图、第一起始年、普通难度。选择原版求职者中接受概率最高的一人，将模型种子 1 生成的完整偏好写入其 fact。保存并在每次试验前重载，核对资金、员工数、偏好、权重及底线。
- 通过 `offerJob` 和 `handleEvent(timeline.EVENTS.NEW_DAY)` 结算。原版组关闭文化影响，自种子 1 开始保留每次记录，取首次录用的种子固定随机条件。这是检验文化能否改变一次实际录用的配对实验，不能据此估计总体招聘率。
- 通过 `gameProject.new(studio)` 构造项目，将实际分和评测分设为 10，倍率设为 1，固定评测随机种子 2026。调用原版 `addReviewRatingReputation`，记录原始声望增量，再按模型的评测受众比例计算八组期望贡献，四舍五入后通过原版声望接口结算差额。此处只验证评测结算，未模拟完整开发、发行、口碑传播或存量流失。原型的差额结算会额外触发声望事件，正式版宜在增量入账前计算。
- 成功后 `results.tsv` 记录版本、加载数、初始状态、各组随机种子、接受概率、实际入职数、原始评测贡献、实际声望变化以及八组期望值。原版行无分组。末行 `complete` 表示招聘、评测和回到菜单流程均通过。
