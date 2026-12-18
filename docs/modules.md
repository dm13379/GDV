# 从发行包定位代码与依赖

在 Windows 仓库根目录解包后运行 `node tools/map.mjs`。工具调用 Windows PowerShell 读取版本资源，用 `tools/asm.mjs` 解码原包，生成 `docs/modules.json`。它只读 `baseline/` 和发行二进制，修改工程后仍可查询原版关系。

## 入口与状态

下图展示指令中的主要调用和回调注册。顺序依据各函数内部指令，分支是否执行需结合行为报告判断。

```text
conf.lua → engine/resolution_handler → love.conf
main.lua
  ├─ load_engine.lua → engine/init.lua → 引擎服务
  ├─ load_game.lua → 游戏系统、场景和扩展
  ├─ math.randomseed(os.time()) → 注册 love.threaderror、love.update、love.draw
  └─ game.onStarted
love.update → Steam 回调分支 → gameStateService.updateStates → 声音与音乐
            → gcm.collectGarbage → coroutineManager.process
love.draw   → layerRenderer.draw
```

`conf.lua` 含游戏版本 `1.1.2.3`。`engine/init.lua` 中可见文件系统挂载、类库、空间索引、翻译、精灵、计时、输入和渲染模块。`load_game.lua` 从 `game/scaling` 开始，最后加载 `game/generic_post_init`。排查行为时按下表进入 `game/` 下的文件，再从索引查找相应全局变量的其他读取者。

| 关注点 | 文件 |
|---|---|
| 状态、时间与日程 | `main_state.lua`、`timeline.lua`、`scheduled_events/scheduled_events.lua` |
| 经营与人事 | `studio/studio.lua`、`finance_history.lua`、`developer/developer.lua`、`team.lua` |
| 项目及事件 | `project/project.lua`、`project/complex_project.lua`、`random_events/random_events.lua` |
| 存档 | `autosave.lua`、`savefile_snapshot.lua` |
| 扩展 | `steam.lua`、`steam_envinit.lua` |

`mods/README.txt` 指定模组入口为 `mods/<名称>/files/main.lua`，其他文件由模组决定加载顺序。`game/steam.lua` 包含 `LoadMods`、`LoadMod` 和 `makeRequireMethod`，`game/steam_envinit.lua` 引用 `MODENV`。不能从主游戏的静态依赖图推出模组加载结果。

## 查询索引

`modules` 按原包路径索引全部 1179 个 Lua 文件。`topLevel` 是主函数的原型编号。`globals` 记录全局读取，`loads` 保留每个全局 `require`、`dofile`、`loadfile` 读取点，以从零开始的 `prototype` 和从一开始的指令位置 `pc` 定位。按下面的命令查看原版游戏模块入口的加载顺序。

```powershell
node -e "console.table(require('./docs/modules.json').modules['load_game.lua'].loads)"
```

1203 个读取点中，1172 个满足连续的 `GGET`、`KSTR`、`CALL` 或尾调用指令模式，参数和目标寄存器匹配，且字面量可映射到包内文件。仅在匹配该调用模式时才记录 `literal`。有字面量但 `file` 为空的目标包括 `ffi`、`utf8`、LÖVE 子模块和发行包缺少的翻译、转储工具。没有字面量的读取点集中于 `engine/extralove.lua`、`engine/md5.lua`、`engine/translation.lua` 和 `game/game.lua`。局部别名、动态路径、定制加载器及全局绑定变化都可能影响实际调用。索引不执行字节码，也不证明分支可达。

格式参考 LuaJIT 2.0 的 [字节码布局](https://raw.githubusercontent.com/LuaJIT/LuaJIT/v2.0/src/lj_bcdump.h) 和 [指令定义](https://raw.githubusercontent.com/LuaJIT/LuaJIT/v2.0/src/lj_bc.h)。

## 原生运行时

`native` 记录 PE 文件位数、文件版本资源和静态导入名。空版本表示缺少版本资源。动态加载、系统最终解析路径和已连接的在线服务不在此表内。

- 启动器和 `love.dll` 的文件版本均为 0.10.2。`lua51.dll` 内嵌 `LuaJIT 2.0.5`，与脚本的版本 1 字节码对应。启动器直接导入 SDL2 2.0.7.0、Lua、LÖVE、Steam API 04.04.91.85 及 Visual C++ 运行库。LÖVE 还导入 OpenAL32 和 mpg123，后两者未提供文件版本。
- **位数冲突**。原启动器、LÖVE 和 Lua 均为 x86，直接导入 `VCRUNTIME140.dll`。随附的 `vcruntime140.dll` 14.16.27024.1 却为 x64，不能供这些模块使用。维护者应检查运行目录和系统中是否有兼容的 x86 运行库，保留原始文件。随附 `msvcp140.dll` 为 14.10.25008.0。120 系列为 12.00.21005.1，主程序静态导入链未引用它们。
- 启动器的 PE 前缀内含 `SteamAPI_Init`、Steam 初始化失败提示与 `RunCallbacks`。保留此前缀也会保留平台依赖。仅运行普通 LÖVE 不能证明 Steam 成就、统计、创意工坊或该启动器的初始化行为。
