# 单机行为差分

在独立工程根目录用 Node.js 22.16 以上版本执行 `node tools/diff/run.mjs --control`。需要可显示图形窗口的桌面。普通回归可省略 `--control`。每次运行先复制当前 `project`，由探针调用原入口。若刚编辑了需要预编译的模块，先执行项目的编译步骤。工作目录、应用数据、存档身份和轨迹均在临时目录中，重启组复用第一组的存档目录。每个进程限时 90 秒。非零退出、缺少完成记录或任一行偏离预期均返回失败。实际及预期轨迹、退出状态和标准流写入 `reports/behavior-{project,restart,control}.json`。只使用本次运行生成的报告。

- `baseline.txt` 和 `control.txt` 取自 `reports/offline-baseline/reports/behavior-project.json` 和 `behavior-control-input.json` 的完整轨迹。前者为原始字节码在独立宿主的实测，后者仅将起始年换为 1989。另存的 `history-baseline.txt` 和 `history-control.txt` 各保留原仓库 `reports/behavior-baseline.json` 和 `reports/behavior-control.json` 的完整 trace 字段，一行一项。前者来自去包宿主加载原始模块，后者来自修改起始年的恢复工程副本。它们是历史观测，运行工具无需原始材料。
- 第一组保留原有 32 项观测。无参 os.time 固定为 1609459200，初始化随机种子，在菜单推进 360 帧并抽绘 3 帧。调用模组环境加载随附示例及子模块，输入第 239 和 241 日检查跨年与事件，再核对战役记录、账本压缩往返、自由模式开局、营销支出、合同收入、首日暂停、弹窗、存档预览、读档、贷款计息和返回菜单。首日单独驱动时间线，读档后重设随机种子再做 3400 次完整更新。
- 第二组重新启动进程，从菜单读取第一组保存的 roundtrip 文件，比较相同的初始化、读档余额、员工人数、游戏时间、难度、分类账及退出记录。预期来自第一组历史轨迹的相应行。原版没有独立重启轨迹，此项验证跨进程持久化。
- 负对照只修改临时副本 `game/timeline.lua` 的起始年。要求相对原始基线首次变化为第 239 日从 1988 变为 1989，且完整结果与同输入负对照一致。

探针接管主循环并使用 OpenAL 空输出。窗口参数、帧状态和退出码不能证明发行程序逐帧画面、可听音频或完整系统事件一致。直接加载示例不能证明自动发现与第三方依赖兼容。本工具没有覆盖所有战役、多人薪资、非零办公室月费及长期经营。

## 订阅输入差异与复现

历史运行加载了订阅。原始 `game/game.lua` 在 `steam.LoadMods()` 后才判断 `game.SHOW_SPLASH_SCREEN`，其初值为真。本机缓存 `2032001451/main.lua` 第 6 行将其改成假。另有 `1816265550` 和 `2189324564` 修改经营相关逻辑。无订阅原始模块实测在第 1 和第 180 帧显示启动画面，历史观测则已进入菜单。普通组第 28 和 29 行的 New Trend 提示及第二月结算顺序也与历史不同，尚不能归因于特定模组。报告的 `historicalDifferences` 保留这些逐行差异。

如持有可信的原运行模组本地副本，按 `目录/模组名/files/main.lua` 布局，追加 `--history-mods 目录` 可对照历史轨迹。该选项将目录复制到隔离工作目录的 mods，仍严格比较每一行，输出文件名前缀改为 `behavior-history-`。未随工具分发第三方模组。加载阶段和次序可能与原订阅系统不同。

从仓库根执行以下 PowerShell 命令可独立复核默认基线。每次新建实验目录，先使用未修改的原始模块，再只换用恢复的时间线源码副本，交由探针修改起始年。第二次执行也会重复普通组和重启组。

```powershell
$probe = (Resolve-Path tools/offline/diff/run.mjs).Path
$lab = New-Item -ItemType Directory ("runtime-lab/compare-" + [guid]::NewGuid())
Copy-Item -Recurse baseline "$lab/project"
Copy-Item -Recurse standalone/runtime "$lab/runtime"
Push-Location $lab
try {
    node $probe
    Copy-Item ../../project/game/timeline.lua project/game/timeline.lua -Force
    node $probe --control
} finally {
    Pop-Location
}
```
