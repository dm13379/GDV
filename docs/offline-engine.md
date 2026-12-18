# 离线运行库选择

从仓库根执行 `node tools/offline/engine.mjs`。输入为仓库中的文件和本机 Visual Studio 18 的 x86 Redistributable CRT。默认查找 `%ProgramFiles%\Microsoft Visual Studio\*\*\VC\Redist\MSVC\14.52.37025\x86\Microsoft.VC145.CRT`。也可将 `GDS_CRT` 指向合法取得的同一版离线 CRT 目录。脚本逐一验证 SHA-256，拒绝夹带旧文件的输出目录。它不下载组件。重建运行库需要先备齐这份 CRT，已生成的 standalone/runtime 不要求安装 Visual Studio。操作系统仍需提供 Windows 通用 CRT、图形与音频驱动。

| x86 组件 | 本次输入与版本 | 用途和许可证据 |
|---|---|---|
| love.exe、SDL2.dll | tools/offline/engine 中的 [LÖVE 0.10.2 win32](https://github.com/love2d/love/releases/download/0.10.2/love-0.10.2-win32.zip) 原文件，SDL 2.0.5 | 无平台初始化的启动器及窗口、输入。LÖVE 许可见 license.txt，SDL 使用 [zlib 许可](https://www.libsdl.org/license.php) |
| love.dll、lua51.dll | 根目录发行版 0.10.2、LuaJIT 2.0.5 | 保留定制目录栈和原编译、执行语义。license.txt 包含 LÖVE 和 LuaJIT 条款，未单独确认定制部分的权属 |
| mpg123.dll、OpenAL32.dll | 根目录发行版，文件无版本字段，以脚本摘要标识 | 解码与音频输出，license.txt 第 126 行起列出 LGPL 和源码站点 |
| msvcr120.dll、msvcp140.dll、vcruntime140.dll | 根目录 12.00.21005.1、14.10.25008.0 与上述 VS 目录 14.52.37029.0 | 启动器和原生库使用的 C/C++ 运行时。根目录的 vcruntime140.dll 是 x64，不能混用。Microsoft 组件须核实相应工具链再分发权 |

原包的 SDL 2.0.7 包含可选控制器提示 SDL_GAMECONTROLLER_ALLOW_STEAM_VIRTUAL_GAMEPAD。这个字符串本身不能证明加载了平台库。选择与上游启动器同包的 SDL，使输入路径不涉及这项设置。没有验证不同物理手柄的行为。发行前还须核实游戏、定制库、Microsoft 组件授权及 LGPL 对应源码提供义务。这里的本机实验不能证明允许公开分发。

## 原型

准备 runtime-lab/love-0.10.2-win32 原版解压目录（缓存 zip 校验值见 tools/run.ps1），生成上述运行库，执行 `pwsh -File tools/offline/engine/probe.ps1`。脚本在两个独立的 APPDATA 和工作目录中运行同一份 Lua，结果写入 runtime-lab/engine-probe 下的 love-0.10.2-win32/probe.txt 和 runtime/probe.txt。

本机两次宿主均报告 0.10.2 Super Toast、x86、全局 steam 为 nil，线程内外 LuaJIT 版本一致，退出码 0。官方整套库使用 2.0.4，getCurrentDirectory、setCurrentDirectory 和 clearCurrentDirectory 均为 nil，无法直接执行 engine/extrafilesystem.lua 的目录保存与恢复。所选组合使用 2.0.5，三项均为函数。清空目录后设置 mods/mod example/files，读取 main.lua 为 638 字节，恢复目录后读取的是探针本身（本次工作树 1302 字节，换行会影响长度）。图形、键盘和音频入口均存在。探针只证明接口、线程和目录读取，不能证明音画输出、实际游戏流程或系统无网络。游戏行为应由差分和独立环境验收判定。
