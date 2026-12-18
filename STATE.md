# Godot 原生重写状态

**范围已确认**。用户选择全量推进，保留原工程，在 `godot/` 建立独立游戏。见[任务书](task.md)与[执行计划](PLAN.md)。

**首轮调查**。仓库没有 Git 远端，无法关联 GitHub 讨论或推送。已安排工具链核对、行为基线采集、功能调查与原型准备。单机工程的历史记录包含自由模式开局、营销支出、合约收入、命名及存档等操作，尚不足以证明完整功能保真。

**验收结论：未通过全量保真验收。** 2026-12-18，Windows x64、Godot 4.8 stable 6b1d9928d。见[复现说明](migration/evidence/README.md)。以下为本次实测。

| 项目 | 结果与证据 |
|---|---|
| 单机采集 | 历史逐行比对通过。主差分使用同一轮 `--projects` 输出，另采集连续与重载对照。[事件调查](migration/evidence/discovery.txt)返回 47 条相关记录，仅涉及 NEW_MONTH 和 CHANGED_LOAN。 |
| 独立开发与发行 | 仅复制 godot 目录，排除 .godot 缓存。[导入](migration/evidence/final-import.log)、[Windows 发布导出](migration/evidence/final-export.log)、[独立图形启动 90 帧](migration/evidence/release.log)均退出 0，无错误或警告。交付目录 `.godot-tools/build/` 内保留 GameDevStudio.exe 与同名 pck。原版文件仍在工作区其他位置，未在干净系统验证。 |
| 图形交互 | 在独立工程副本上启动主场景，选择自由模式、分配四项属性、确认创始人、命名、切换三倍速和暂停、借款、存档、还款、读档。读档恢复资金 450000、贷款 50000。[运行日志](migration/evidence/ui6.log)和[截图](migration/evidence/screens/)。测试使用按钮信号和键盘输入，未验证全部鼠标命中位置。 |
| 三年经营 | [三年记录](migration/evidence/long-run.json)检查每笔资金变化、36 个月结算和第 240、480、720 天跨年。首年末恢复后并行比较后两年关键状态，退出 0。仅覆盖自由模式单一经营规模。 |
| 原版差分与跨进程 | [最终差分日志](migration/evidence/diff9.log)中保存路径 662 条、7 项差异，第二进程恢复路径 640 条、5 项差异。两者各自退出 1。原生恢复和原生连续的续玩记录、逐日市场与最终快照没有额外差异。隔离副本贷款利率翻倍后正确新增第二次月结差异。 |

**未解决差异**。单机连续运行时竞争公司 2 首发在第 100 天，原生约第 95 天。单机重载时团队增益转负，第 250 天仍未发行。第 96 天 PC 基值预期 100，实测 116.838886；第 100 天起媒体曝光涉及的项目状态和抽样不同。详见[竞品分析](migration/rivals/reload.md)。保留原生存档的连续性，不把差异视作通过。另有一次早期无头启动退出时报告 4 个对象和 2 个资源仍在使用，详细日志运行与最终发布图形运行均未复现，原因未定。

**未验证范围**。未证明全部战役、事件和经济阶段、各类研发与发售、复杂办公室、完整员工生命周期、视觉音频及输入体验等价。未实测编辑器断点调试。后续历史记录只对应各自工程。

---

# 工程验收记录

## 本轮单机迁移

用户确认使用当前环境，仅本地构建。工作区已有原始发行材料、恢复工程及历史行为记录。本轮以 `standalone/` 为独立工程目录，分工和执行顺序见 [计划](PLAN.md)。历史环境与原版共享平台组件，历史结果无法证明在断网且未安装 Steam 的干净系统中运行。

2026-12-18 本机复建得到相同发行文件。无订阅与三个历史扩展的两组差分均通过 32 项、重启 11 项、负对照 32 项。两个旧档在隔离副本加载。静态审计与七类 ETW 观测未发现目标依赖。**断网净机验收未完成**。复现命令、证据和限制见[本机验收](docs/offline-acceptance.md)。

## 历史恢复验收

2026-12-18 在 Windows x64、Node.js 26.15.1、PowerShell 7.7.1 和系统 32 位 Windows PowerShell 上执行。发行版本 1.1.2.3，LÖVE 0.10.2，LuaJIT 2.0.5。原件来自本地提交 51b4238，仓库未配置远端。

## 恢复与可复现性

在工作区内新建 acceptance/，仅复制发行 exe、DLL、图标、说明、mods、mods_staging、tools 和 vendor/luajit-decompiler-v2.exe，创建空 docs 与 reports，按 [README](README.md) 顺序从 extract 运行至 asm check。该目录与根工程共用操作系统、显卡驱动、运行库及 Steam 环境，未使用全新操作系统。

- 提取 1527 条 ZIP 记录。首次候选 925 个匹配，254 个不同，其中常量 119、操作数 130、操作码 3、指令数量 2。
- 修复后 975 个直接加载，204 个预编译后加载，1179 个模块剥离调试信息后的转储均与发行模块一致。干净目录与根目录的 [映射文件](tools/equiv-report.json) SHA-256 同为 416264fb9b9e67e9640942a05b845fde73645b0fcdca00bd1bbd99db709a8f9f。执行 node tools/equiv.mjs compile 后 204 个模块无需更新。
- node tools/map.mjs 成功。汇编导出及 check 均报告 1179 个原件可逐字节回编。原始注释、排版、调试位置、已被编译消去的写法或名称无法由此证明。

## 行为和成品

在干净恢复目录运行 node tools/diff.mjs --control。[解包基线](reports/behavior-baseline.json) 与 [恢复工程](reports/behavior-project.json) 32 项观察完全一致。将临时副本起始年从 1988 改到 1989 后，[负对照](reports/behavior-control.json) 在第 9 项首次检出变化。三个进程均以 0 退出。

实际观察包括窗口和初始化、示例模组、跨年、事件、自由模式开局、营销支出 4200、合同收入 12500、首日弹窗、320×180 存档预览、读档后余额 408300 和一名员工、贷款 50000。第二个月末扣息 333.33333333333，第三个月余额 457966.66666667，随后返回菜单。实验使用去包宿主、插桩入口和受控输入。详见 [差分方法](tools/diff/README.md)。未覆盖所有战役、多人薪资、办公室月费、长期经营、全部资源、第三方模组及联网功能。

在根目录运行 node tools/pack.mjs build 及 pwsh -File tools/run.ps1 original -Observe 和 dist -Observe。[原版](reports/original.png) 与 [重建版](reports/dist.png) 均显示蓝色办公室，标题为 Game Dev Studio 1.1.2.3，正常退出。原版截图右下有 Steam 浮层，重建截图没有。两边均加载创意工坊订阅，不能据此推断逐帧、音频或所有外部服务一致。

## 独立开发

执行 node tools/portable.mjs，进入不含原始发行 exe 的 portable/。首次独立运行缺少官方启动器导入的 MSVCR120.dll，退出码 0xc0000135。已修复导出工具并重新生成独立目录。使用 [便携说明](tools/portable.md) 中的开发启动器和隔离存档环境，观察到游戏标题并正常关闭，退出码 0。预编译命令成功。独立目录与根目录构建的 game_dev_studio.exe SHA-256 均为 a6b0a138aecbde11814168ce1e2adc42d20dd242c90b4c5cd63ec83182f4150f。

在 portable/ 执行 node tools/debug.mjs，engine/vector.lua 第 4 行捕获 a=(7,11)、b=(3,5)。独立调试入口运行原加法得到 (10,16)，将临时副本横坐标改为减法并重新构建、执行后得到 (4,16)，均保持原对象身份。该实验验证向量模块的源码调试与修改路径。系统仍须提供 x86 VC++ 运行库，发行宿主及调试实验依赖可用的 Steam 环境。
