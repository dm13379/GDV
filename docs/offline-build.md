# 单机开发与构建

将整个独立工程放在可写的 Windows x64 目录。日常操作在本文件所在目录打开 PowerShell。随附的 Node.js v26.15.1 x64 来自生成工程时使用的本机安装，许可见 node-LICENSE.txt，来源为 https://github.com/nodejs/node/blob/v26.15.1/LICENSE 。编译还需要系统的 32 位 Windows PowerShell 5.1、.NET Framework 和可用的 Add-Type。游戏使用 runtime 中的 32 位运行库，图形和音频仍需系统驱动。

## 修改与构建

使用 UTF-8 修改 project/ 下的 Lua 文本和资源。若同名文件在 editable/ 中存在，只改 editable/ 中的源码。project/ 中对应的文件以十六进制 1B 4C 4A 开头，由编译器生成。保留 editable/layout.json，它记录已生成文件的指纹和常量表键序。编译器检测到字节码被手工改动时会中止。

```powershell
.\node.exe tools/compile.mjs
.\node.exe tools/run.mjs
.\node.exe tools/build.mjs
Push-Location dist
try { Start-Process .\game_dev_studio.exe -WorkingDirectory $PWD -Wait } finally { Pop-Location }
```

开发启动与构建都会先编译 editable/，其余源码由引擎加载时编译。修改后退出游戏并重新启动。开发启动使用 runtime/ 作为工作目录，用户目录隔离到 profile/，本地示例位于 runtime/mods/mod example/files/。发行版使用自己的工作目录和系统用户目录。首次打开发行版前请备份既有用户存档。

发行只需 dist/ 整个目录。构建按路径排序、固定 ZIP 时间戳，拼接运行器和游戏包，从 tools/runtime.json 列出的文件复制运行库与许可，输出 reports/build.json 中的 SHA-256 和包内文件清单。重建会覆盖同名输出并保留已有用户文件。分发前将曾用于游玩或手工添加过文件的 dist/ 改名保存，再构建干净目录。发行版的本地扩展放在 dist/mods/模组名/files/main.lua。

实验可用 `.\node.exe tools/build.mjs 源码副本目录 新输出目录`。自定义输入必须是已编译 editable/ 后复制的完整 project/，构建器不会用主工程的预编译结果覆盖实验输入。

## 验证命令

```powershell
.\node.exe tools/debug/run.mjs
.\node.exe tools/diff/run.mjs --control
.\node.exe tools/compat/run.mjs
.\node.exe tools/audit/audit.mjs
powershell.exe -NoProfile -File tools/audit/observe.ps1
```

兼容实验默认读取 APPDATA 下 game_dev_studio 目录，可追加指定包含 savegames 子目录的旧配置目录。差分实验使用封装在工具内的历史观察作为对照，实际覆盖范围以各工具的输出为准。独立运行时无需原始发行程序。

## 重新迁移

仅在恢复仓库根目录执行 `node tools/offline/build.mjs`。输入为已恢复的 project/、editable/、原版运行库、示例扩展及仓库内的工具。原始材料的恢复步骤见仓库 README.md，首次生成还需要与上述版本一致的 Windows x64 Node.js 和引擎说明中指定的 x86 CRT。已有 standalone/ 会完整移入新的 standalone-backup-*/standalone/，随后生成运行库、迁移源码、复制开发环境并构建。迁移不会自动合并旧独立工程中的手工修改。日常重新构建请使用独立工程自己的 tools/build.mjs。
