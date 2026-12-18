# 独立性审计

## 静态对照

从仓库根执行下列命令。第一条只读原件，后两条切换到独立目录并用随附 Node 扫描。日常独立验收只需最后一条。

```powershell
node tools/offline/audit/audit.mjs --original
Set-Location standalone
.\node.exe tools/audit/audit.mjs
```

两次分别在各自工作目录写入 `reports/audit-original.json` 和 `reports/audit-standalone.json`。原件必须检出启动器直接导入 `steam_api.dll` 和融合包中的 `game/steam.lua`。独立扫描覆盖根目录文件、editable、project、tools、runtime、dist。报告中的 `images` 记录每个 EXE 和 DLL 的 SHA-256、机器类型、普通和延迟导入。按导入名在同一发行目录继续查找对应 DLL 的记录即可追溯传递依赖。系统库解析、运行时搜索顺序和动态加载以动态取证补充。

两次均按 ZIP 目录展开融合 EXE，检查条目数量、名称、解压长度及 CRC，单独扫描宿主和游戏文件。独立发行宿主还必须和开发用 love.exe 的散列一致。发现平台 PE 导入或明确 API、客户端、社区地址、应用号等引用会在 `violations` 留证并令独立扫描失败。审计工具自身包含检测项，工具内的字符串列入 `markers` 供复核，PE 导入检查照常执行。

逐项审阅 `markers` 的文件位置和上下文。原始字节字符串包括 LuaJIT 常量和文件名，可能命中咖啡蒸汽、蒸汽朋克、`versusTeam`、OpenAL 的 `PREFAB_WORKSHOP` 等。字符串存在不能证明发生调用。动态拼接、非 ASCII 编码和纹理图像中的文字可能漏检。该解析器只支持本项目的融合 ZIP 布局。结果不包含 reports、个人 profile 或开发者另外安装的模组。

## 动态观测

在独立目录用管理员 PowerShell 执行。默认依次运行源码工程和发行包，也可加 `-Mode dev` 或 `-Mode dist` 选一项。用 `-Tool` 指定无参数 Node 入口时会实际执行该工具及其正常写入。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/audit/observe.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tools/audit/observe.ps1 -Tool tools/audit/audit.mjs
```

观察器隔离 APPDATA 和 LOCALAPPDATA，工具模式保留独立目录作为工作目录。游戏运行 20 秒后请求关闭，15 秒仍无响应会强停并报告失败。检查 `reports/observe-dev.json`、`reports/observe-dist.json` 或对应工具名的报告，结合标题、退出、进程树、映像加载、文件打开尝试和 IPv4/IPv6 事件判断。网络事件使用载荷 PID，文件记录去重，打开尝试不代表已成功读取。注册表、进程、服务、活动网卡快照用于识别验收环境。观察器不会断网或调整服务。

ETW 会话使用独立名称。原始 ETL 包含系统活动，正常清理后仅保留筛选结果。异常中断时按对应目录名执行 `logman stop GDS-<UUID> -ets` 并清理该目录的 `reports/GDS-<UUID>/session.etl`。报告含本机路径，请留在本地。事件丢失、系统代办访问、未触发分支和采集窗口之外的活动均可能漏检。无命中不能代替未安装客户端、无后台服务、网络断开的干净 Windows 实机验收。
