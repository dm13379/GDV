# Windows 启动与观测

在仓库根使用 PowerShell 7，先按构建说明生成 runtime、project，运行 dist 前还需已构建 dist。运行需要交互式图形环境及系统 x86 Visual C++ 运行库。原启动器和混合开发环境的进程模块都显示系统 VCRUNTIME140.dll 与发行 MSVCP140.dll。发行 vcruntime140.dll 为 x64，开发环境排除该文件，安装系统 x86 运行库后再运行。

```powershell
pwsh -File tools/run.ps1 setup
pwsh -File tools/run.ps1 dev
pwsh -File tools/run.ps1 steam
pwsh -File tools/run.ps1 original -Observe
pwsh -File tools/run.ps1 dist -Observe
```

- setup 从 [官方发布](https://github.com/love2d/love/releases/tag/0.10.2) 缓存 love-0.10.2-win32.zip。脚本校验首次下载记录的 SHA256，官方 API 没有提供独立摘要。后续可离线复用 runtime-lab/love.zip。
- dev 自动执行相同准备步骤。官方 love.exe 加载发行 DLL，直接打开 project。该组合保留原生文件系统扩展和 LuaJIT 2.0.5，没有 Steam 全局表。只用官方全套 DLL 实测得到 LuaJIT 2.0.4，缺失游戏使用的 love.filesystem.getCurrentDirectory。基线副本加观测入口运行混合环境，mainMenu.showing 从 false 变为 true。dev 实测窗口标题为 Game Dev Studio 1.1.2.3，20 秒图像显示蓝色办公室背景。
- steam 以发行前缀运行 project。original 与 dist 运行各自完整融合程序。这三种模式在工作目录写入 steam_appid.txt，使用 773580，需要已登录并拥有游戏的 Steam 客户端。原启动器在当前环境缺少 AppID 时返回 1。原版实测自动加载 Steam 订阅，云服务、账号状态和创意工坊仍会影响行为。请在专用测试账号及受控订阅环境进行可重复测试。
- 每种模式的子进程工作目录、APPDATA 和 LOCALAPPDATA 为 runtime-lab/profiles/模式名。首次启动复制 mods 与 mods_staging。后续保留配置、存档及工作目录的模组副本。发行逻辑同时使用资源父目录与工作目录，编辑本地模组时需要同步工作目录副本。

附加 -Observe 时，脚本等待 20 秒，输出进程路径与标题，利用 PrintWindow 保存当前游戏客户区至对应目录 window.png，再请求关闭。未加该参数时由开发者正常操作和退出。窗口观测受焦点、图形驱动和动画影响，静态背景无法证明菜单可交互，截图也可能包含个人 Steam 通知，请勿提交。差分测试需单独执行。
