# Game Dev Studio 1.1.2.3 工程恢复

## 单机工程

从已有恢复基线生成单机工程，在仓库根执行 `node tools/offline/build.mjs`。重新迁移前请保存独立工程中的修改。日常开发在 `standalone/` 内执行下列命令。

- `node tools/compile.mjs` 编译源码。
- `node tools/run.mjs` 启动开发版。
- `node tools/build.mjs` 编译并生成 `dist/game_dev_studio.exe`。

查阅 [验收记录](STATE.md) 确认实际验证范围。下文记录原发行版本的恢复流程，涉及原平台环境。根目录的 `dist/` 和 `portable/` 属于恢复阶段。

## 历史恢复工程

从已有工作区开发时，直接编辑 project/ 下的文本 Lua 和资源。若同名文件存在于 editable/，请编辑 editable/ 那份源码，再运行 `node tools/equiv.mjs compile`。对应的 project/ 文件是编译产物。保留这一步可以让 LuaJIT 按发行包的顺序重建常量表。修改前保存自己的版本，避免重做恢复覆盖工作。

## 开发与发布

在 Windows x64 上使用 Node.js 26、PowerShell 7、系统自带的 32 位 Windows PowerShell 和 x86 VC++ 运行库。在仓库根执行下列命令。

- `pwsh -File tools/run.ps1 dev` 启动独立开发环境。首次准备官方启动器需联网。保留发行 DLL 才能使用游戏依赖的文件系统接口。
- `node tools/debug.mjs` 在隔离副本中检查向量运算的局部变量，并修改逻辑再构建。见 [调试说明](docs/debug.md)。
- `node tools/pack.mjs build` 生成 dist/game_dev_studio.exe 及依赖。用 `pwsh -File tools/run.ps1 dist` 启动。发行宿主需要 Steam 环境，订阅内容可能影响结果。详见 [运行环境](docs/runtime.md)。
- `node tools/portable.mjs` 导出独立开发目录 portable/。已有目录时传入新的输出目录名。将工作区内的授权材料用于本地开发，交付前需自行确认分发权。

## 从原始材料恢复

在没有开发改动的干净副本中按顺序运行。保留根目录发行件、mods、mods_staging、tools 和随仓库提供的反编译器。任一步报错时先解决原因。

```powershell
node tools/pack.mjs extract
node tools/source.mjs
node tools/equiv.mjs recovered
node tools/repair.mjs
node tools/manual/restore.mjs
node tools/equiv.mjs
node tools/map.mjs
node tools/asm.mjs export
node tools/asm.mjs check
```

[原件清单](baseline.json) 记录来源。baseline/ 为解包基线，recovered/ 为自动反编译候选。[反编译说明](tools/source.md)、tools/repair.mjs、tools/manual/ 和 tools/debug/ 记录自动转换及人工修复。采用哪份源码见 [模块映射](tools/equiv-report.json)。[编译比较](tools/equiv.md) 说明筛选方法。[模块说明](docs/modules.md) 配合 docs/modules.json 查阅加载关系。需要检查原指令时使用 [汇编工具](docs/asm.md)。

## 行为验证

运行 `node tools/diff.mjs --control`，详见 [实验方法](tools/diff/README.md)。保留可检测的故意修改作为负对照。独立观察发行程序与构建产物时，分别执行 `pwsh -File tools/run.ps1 original -Observe` 和 `pwsh -File tools/run.ps1 dist -Observe`。

去除调试信息后编译结果一致，不能证明原始注释、命名、行号、调试反射或所有运行路径一致。原版融合程序的窗口观察与解包模块插桩实验分别提供外部和内部证据。完整验收范围见 [会话记录](STATE.md)。
