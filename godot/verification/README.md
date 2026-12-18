# 独立模拟验证

从 Godot 项目目录运行。将 `godot` 换成本机 Godot 控制台程序路径。每个新实验使用单独的输出目录。

```powershell
$out = New-Item -ItemType Directory -Path (Join-Path $PWD (".godot/replay-" + [guid]::NewGuid()))
godot --headless --path . --script res://verification/replay.gd -- $out.FullName save
godot --headless --path . --script res://verification/replay.gd -- $out.FullName restart
```

首进程保存后继续模拟，次进程读档并重复相同的操作。两进程都应输出 `REPLAY_DONE`、零差异并正常退出。检查控制台是否有脚本错误。若前者没有写出续玩记录，后者无法完成比较。

此目录下的 JSON 数据来自单机工程的独立观测，仅供验证。更新时必须从单机重新采集并审查首个变化。禁止用原生程序的实际输出替换这些文件。原生游戏运行无需采集工具。
