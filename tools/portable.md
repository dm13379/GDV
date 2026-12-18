# 独立开发目录

在 Windows 上使用 Node.js 26 和 Microsoft Visual C++ 2015–2022 x86 运行库。目录内已提供官方 LÖVE 0.10.2 Win32 开发启动器、原发行宿主及游戏依赖。原包的 vcruntime140.dll 为 x64，故本目录由系统提供 x86 版本。保留两份许可文件和 project 中的第三方声明。

从本目录打开 PowerShell，执行以下命令将开发存档与日常存档分开。

```powershell
$env:APPDATA = $env:LOCALAPPDATA = "$PWD/profile"
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
& .\runtime\developer.exe "$PWD/project"
```

使用 UTF-8 编辑 project 内已转为文本的 Lua 文件。以十六进制 1B 4C 4A 开头的文件仍是 LuaJIT 字节码，禁止用文本编辑器保存。若模块在 editable 下有对应源码，请修改该源码并执行 node tools/equiv.mjs compile 更新 project，保留 editable/layout.json。编译需要 Windows x86 PowerShell 和随附的 runtime/lua51.dll。退出游戏后重新启动以加载修改。

可执行 node tools/debug.mjs 在临时副本中检查 engine/vector.lua 的加法断点、局部变量以及将加法改为减法后重新构建的结果。此实验需要保留已恢复的向量加法原文。

执行 node tools/pack.mjs build 生成 dist/game_dev_studio.exe 和 dist/build.json。构建读取 project 和 runtime，使用发行版分离出的 runtime/love.exe 作为宿主。执行以下命令从单独工作目录运行成品。Steam 功能需要客户端和有效授权，官方开发启动器和发行宿主的 Steam 初始化环境存在差别。

```powershell
Push-Location .\dist
try {
    Set-Content steam_appid.txt 773580 -Encoding ascii
    Start-Process .\game_dev_studio.exe -WorkingDirectory $PWD -Wait
} finally {
    Pop-Location
}
```
