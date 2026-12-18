# 原版依赖与单机迁移检查表

基线为工作区 1.1.2.3。下图按调用关系整理。原生层的导入或符号只能证明二进制包含这些入口，不能证明执行顺序。表内的验收列描述应观察的结果，实际通过范围见 [STATE.md](../STATE.md)。

```mermaid
flowchart TD
  EXE[原版 EXE 的 50176 字节宿主] --> API[steam_api.dll]
  EXE --> LOVE[LÖVE 与 LuaJIT]
  LOVE --> Main[main.lua]
  Main --> Load[load_game.lua]
  Load --> Env[MODENV 与文件系统加载器]
  Env --> Local[本地 files/main.lua]
  Main --> Start[game.onStarted]
  Start --> Preferences[读取配置]
  Preferences --> LoadMods[steam.LoadMods]
  Local --> Loaded[loadedModDirectories]
  Loaded --> Registry[workshop.loadMods 登记本地名称]
  LoadMods --> Registry
  Registry --> Sub[读取并执行订阅项]
  Sub --> Post[主题与类型重建及 POST_MODS_LOADED]
  Main --> Frame[love.update]
  Frame --> Callback[steam.RunCallbacks]
  Callback --> Stats[成就与统计]
  Callback --> Query[查询 上传 预览]
  Query --> Active[activeModData]
  Registry --> Active
  Active --> Save[存档元数据与缺失提示]
  Stats --> Progress[存档进度]
```

## 证据与复查方法

- 原件来自根目录和 `baseline/`。参见 [模块索引说明](modules.md)。在已解包的根目录运行 `node tools/map.mjs` 可生成 `docs/modules.json`。其中 `native` 给出静态导入，`modules` 给出原始字节码的全局读取与加载点。下面的查询包含二进制模块，能找出直接调用者，不能发现所有别名、字符串拼接或第三方扩展。

  ```powershell
  node -e "for (const [file,m] of Object.entries(require('./docs/modules.json').modules)) {const keys = Array.isArray(m.globals)?m.globals:Object.keys(m.globals); const names = keys.filter(k=>['steam','achievements','workshop','MODENV'].includes(k)); if(names.length)console.log(file,names.join(' '))}"
  rg -ali 'steam|workshop|773580|achievement' baseline mods mods_staging
  rg -aoi 'SteamAPI_[a-zA-Z0-9_]+' game_dev_studio.exe | Sort-Object -Unique
  ```

- 以下 Lua 路径相对 `project/`。预编译模块的行号来自 `editable/` 恢复文本，原始指令以 `baseline/` 为准。引用恢复文本用于解释调用，不能还原原始注释与调试行号。
- [原版运行记录](../STATE.md)、[启动方法](runtime.md) 和 [原版截图](../reports/original.png) 记录了缺 AppID 退出、可用客户端下订阅加载与浮层。历史 [行为观测](../reports/behavior-baseline.json) 来自去包原宿主和受控输入，包含示例 Mod、跨年、开局、资金、存读档及贷款。它不能证明每个线上分支都实际执行过。原版资料只用于对照。

## 生命周期与处置

| 阶段与责任 | 原版来源、调用者与数据 | 单机边界与验收方法 |
|---|---|---|
| 原生启动及退出 · 平台 | `tools/pack.mjs:23–32,83,122` 取原 EXE 前缀并复制运行库。该 x86 宿主直接导入 `steam_api.dll`。可查到 `SteamAPI_RestartAppIfNecessary`、`Init`、`RegisterCallback`、`RegisterCallResult`、`RunCallbacks`、`UnregisterCallResult`、`Shutdown`。 | 替换宿主，同时查开发与融合 EXE 的直接、传递导入和运行模块。用原版作阳性对照。空工作目录无 AppID 时检查启动、正常关闭、进程退出及再次启动。 |
| 引擎初始化 · 单机 | `conf.lua`、`engine/init.lua` 与 `engine/extrafilesystem.lua:69–138` 依赖 LÖVE 文件系统扩展。原版 SDL2 中有 `STEAM_VIRTUAL_GAMEPAD` 字符串。 | 按 [运行记录](runtime.md) 区分官方整套 DLL 缺少的接口和原版扩展。检查 VM 版本、目录切换与还原、输入和运行模块。字符串本身无法证明调用。 |
| 模块加载 · 混合 | `load_game.lua:14–16,108–111` 加载平台、成就、工坊和 Mod 环境。原 `game/steam.lua:3–44` 在平台判断之前安装 `modEnvInitializer`，递归 require 共用单个 Mod 的环境。原 `game/steam_envinit.lua` 提供 `MODENV`。 | 保留本地入口、嵌套加载与环境隔离。用真实 Mod 观察功能和加载目录，分别核对成功、失败列表与后续主游戏资源路径。 |
| 延迟启动 · 混合 | `game/game.lua:564–580` 在读取偏好后有条件调用 `steam.LoadMods`。经 `game/steam.lua:88` 到 `game/workshop.lua:210–269`，先登记本地目录，再经 `GetInstalledModData`、`LoadMod` 处理订阅。 | 独立完成本地登记。比较 Mod 效果、主题和类型后处理、`POST_MODS_LOADED` 及质量列表重建的顺序。只看入口执行成功会漏掉存档登记丢失。 |
| 帧更新与异步事件 · 平台 | `main.lua:39–40` 每帧派发回调。`game/steam.lua:48–58,92–123` 接收成就、统计、创建、上传、分页、预览及失败通知。`game/workshop.lua` 的查询、预览、上传与更新请求改变列表、按钮和进度。 | 同时移除请求、回调、监听者及其等待状态。查看残留加载点和全局访问，在连续帧核对状态更新、音乐、垃圾回收、协程及菜单响应。 |
| 主菜单与资源 · 混合 | `game/gui/gui.lua:1276–1290,1483` 加载工坊控件及按钮。`game/menus/main_menu.lua:280–301` 用工坊按钮定位本地列表和地图编辑器。`show_local_mods_button.lua` 调用 `createLocalModMenu`。四种 `localization/*_keys.lua` 和通用 `console_checkbox.lua` 也有相关键。 | 删除专属控件与专用翻译，独立定位本地按钮。逐语言打开菜单、Mod 列表、控制台选项与地图编辑器，检查引用、遮挡与缺键。 |
| 偏好 · 平台 | `game/config_saving.lua:112–118,178` 用 bitser 编解码 `workshop.disabledMods`。启用、禁用时写用户偏好并派发事件。 | 隔离旧配置，检查原文件哈希不变和单机配置重启后保持。订阅禁用表不能解释成本地目录列表。 |
| 成就 · 混合 | `game/achievements.lua` 将统计、解锁、进度提示发往平台。合同完成、员工人数与离职、月结、资金、诉讼、授权、对手、引擎、评分、主机发布、教程与剧本通关会触发。详见下表。 | 去掉平台读写及专用触发，比较触发前后的资金、合同、人员、评价和通关结果。不能通过伪造解锁状态实现。 |
| 存档 · 混合 | `game/game.lua:754,908,1219–1220` 保存成就进度及 `activeModData`，读回进度。`game/achievements.lua:261–268` 仅序列化 `progress`。`game/workshop.lua:483–522` 用单元素名称或名称加 ID 区分依赖。`game/gui/main_menu/save_game_selection_button.lua:47–108` 展示缺失项。 | 旧进度按数据保留，不能据此推导账号解锁。用副本核对读写往返、重启恢复、名称匹配、带 ID 项缺失提示及原文件完整性。同名本地包不能证明订阅 ID 已满足。 |
| 存后退出 · 单机 | `game/game.lua:649–656,919–923,1054,1125–1128` 有保存退出、清理及 `love.event.quit` 路径。 | 分别测试返回主菜单、直接关闭、存后退出及新进程读档。检查退出码、残留进程和恢复状态。 |

### 成就调用者

以下路径相对 `game/`，由原始全局索引及间接调用点归组。

| 触发域 | 文件 |
|---|---|
| 合同、月结与经营 | `contract_work/contractor.lua:838` → `contract_work/contract_work.lua:94`，`studio/studio.lua`、`rival_game_companies/rival_game_company.lua` |
| 研发、发布及评价 | `engine/engine.lua`、`game/project.lua`、`platform/player_platform.lua`、`review/review.lua` |
| 完成条件与排除规则 | `game.lua`、`gametypes/gametypes.lua`、`gametypes/scenario_{back_in_the_game,console_domination,pay_denbts,ravioli_and_pepperoni}.lua`、`gametypes/tutorial_{construction,employees,projects}.lua` |

### 开发与发行工具

| 原版路径 | 影响与验证 |
|---|---|
| `tools/run.ps1:28–42`、`tools/diff.mjs:24–30`、`tools/debug.mjs:16` | 旧运行分支和实验会写 AppID 773580，差分还过滤一类平台日志。独立入口应在没有这些文件的工作目录保留原始错误输出，检查运行前后文件及调试断点。 |
| `tools/portable.mjs:20`、`tools/pack.mjs` | 旧便携导出显式携带平台 DLL，重打包会复用原宿主。检查重新生成后的运行库、构建输入与发行目录，再把独立目录移出原发行目录运行。 |
| `tools/manual/restore.mjs:34`、`mods_staging/README.txt`、`mods/README.txt` | 恢复脚本仍需复原旧模块，上传暂存目录只服务发布，旧本地说明含社区链接。迁移应在恢复后执行。日常开发与发行检查不再需要上传目录、原恢复工具或链接。 |

### 文本命中的边界

`textures/spritesheets/main_menu.txt:7–12` 与 `main_menu_coffee.lua` 的 `main_menu_coffee_steam_*` 为咖啡热气动画。`game/game/theme.lua` 与 `tasktypes.lua` 的 `steampunk` 是主题。`project_team_selection.lua` 的 `versusTeam` 是队伍比较变量。`dialogue/scenarios/developer_commentary.lua:154,192,1163,1568` 为开发者对评价、讨论和分成的叙述。这些内容没有提供平台接口，删除会改变单机表现。
