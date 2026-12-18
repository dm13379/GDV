# 单机迁移本机验收 · 2026-12-18

**未达到断网净机验收条件。** Windows x64 现场存在 Steam 注册项、客户端进程、运行中的 Steam Client Service 和两张活动接口。未改变服务、网络或订阅。以下实测只说明当前环境中执行过的路径。ETW 和旧档报告含机器信息，留在本地。

## 构建和原件对照

在仓库根执行 `node tools/offline/audit/audit.mjs --original`。原件 1439 个文件、11 个 PE、3 项告警，检出启动器导入 steam_api.dll 和融合包中的 game/steam.lua，见 `reports/audit-original.json`。

运行 `node tools/offline/build.mjs`。第一次兼容实验没有发现示例 Mod，修正目录切换后重新生成。后续只追加同步差分工具及 ETW 观察器。在 standalone 下用随附 Node 重建，185 个预编译项无需更新。两次发行 EXE 的 SHA-256 均为 `cbd848dcc0b207f9c6a53d4df8af3029ce9ad79fe8165f93dc885201a65c1a74`。见 `standalone/reports/build.json`。本轮以现有恢复结果为输入，未重新从原始字节码执行全部恢复。

## 独立目录复现

在 standalone 中执行下列命令，ETW 需要提升权限。三项同名 run.mjs 分开保存。下文未指明位置的报告均位于 standalone/reports。

```powershell
function Invoke-GameObservation {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/audit/observe.ps1 @args
    if ($LASTEXITCODE) { throw "ETW failed" }
}
Invoke-GameObservation -Tool tools/build.mjs
Invoke-GameObservation -Tool tools/debug/run.mjs
Move-Item -LiteralPath reports/observe-run.json -Destination reports/observe-debug.json -Force
Invoke-GameObservation -Tool tools/diff/run.mjs -ToolArguments --control
Move-Item -LiteralPath reports/observe-run.json -Destination reports/observe-diff.json -Force
Invoke-GameObservation -Tool tools/compat/run.mjs -ToolArguments "$env:APPDATA/game_dev_studio"
Move-Item -LiteralPath reports/observe-run.json -Destination reports/observe-compat.json -Force
Invoke-GameObservation -Tool tools/audit/audit.mjs
Invoke-GameObservation
```

| observe-*.json | 进程数 | 观察结果 |
|---|---:|---|
| build | 6 | 构建哈希一致 |
| debug | 4 | finance_history.lua 第 90 行断点，month=12、id=loans、value=-500、before=1000。开发源码得到 500，改动并重建的融合包得到 1500 |
| diff | 4 | 原始解包无订阅轨迹 32 项、重启读档 11 项、负对照 32 项均匹配 |
| compat | 3 | 两份旧档成功加载，输入与副本散列一致 |
| audit | 1 | audit-standalone.json 共 3062 文件、19 个 PE、28 个命中文件、0 项告警 |
| dev | 1 | Game Dev Studio 1.1.2.3，读取示例 Mod 的入口及子文件，正常关闭 |
| dist | 1 | 同标题，空 mods 目录，正常关闭 |

七组根进程退出码均为 0。ETW 在这些进程树中未记录平台路径命中或网络事件。开发者访谈提及 Steam，另有蒸汽朋克、咖啡动画、音频预设和检测器字符串。命中不等于依赖。动态拼接、系统代办、未触发分支和 ETW 丢事件仍可能漏检，见[审计边界](offline-audit.md)。观察器、系统工具本身和恢复流程不在子进程观测范围。

## 行为和输入

首次对历史记录比较在第 1 和 180 帧出现开场与菜单布尔值翻转。用原始 baseline 副本、独立 runtime 和同一探针复现这两处变化。原始副本仅替换为恢复的 timeline.lua 并改起始年到 1989，另获负对照。原始轨迹保留在仓库根 reports/offline-baseline/reports/behavior-{project,control-input}.json。实际迁移版的 behavior-{project,restart,control}.json 在第 9 项首次检出 1988 变为 1989。覆盖开局、事件、收支、存读、月息与返回菜单，详见[差分方法](offline-diff.md)。

历史缓存 2032001451 的 main.lua 第 6 行关闭开场。将该扩展及 1816265550、2189324564 的本机缓存分别复制到 runtime-lab/history-mods/编号/files，使用 standalone 的 project 和 runtime 副本，在 runtime-lab/history 下执行 `../../standalone/node.exe ../../standalone/tools/diff/run.mjs --control --history-mods ../history-mods`。历史 32 项、重启 11 项、控制组 32 项均匹配，见该目录 reports。未改动用户订阅。此结果不能推断所有模组都能脱离订阅服务。

compat.json 记录第一份自由模式存档载入 8 人、400000，预览两条引用含一个数字 ID，触发缺失警告。第二份载入 71 人、约 2754063358.6444，无预览，无法据此判断缺失项。未覆盖原档或恢复缺失内容。另在 runtime-lab/etw-localmod 放置发行目录与观察器副本，复制 runtime/mods/mod example 到 dist/mods 后执行上述观察命令加 `-Mode dist`。该目录 reports/observe-dist.json 记录入口 files/main.lua 与 extrafolder/other_file.lua，控制台输出两条加载成功信息。

未逐项验证所有战役、长时经营、第三方扩展、音频输出、逐帧图像、全部界面交互或故障恢复。插桩测试与未插桩发行窗口观测各有范围，不能证明完整等价。自定义运行库与第三方内容的公开再分发权未核定。
