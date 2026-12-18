# Windows x64 开发环境

使用 [Godot 4.8 stable 官方标准版](https://github.com/godotengine/godot/releases/tag/4.8-stable)，无需 .NET。此次通过 [GitHub 最新正式版接口](https://api.github.com/repos/godotengine/godot/releases/latest) 确认版本。为复现结果，请固定编辑器与导出模板的版本。

| 官方文件 | 发布资产 SHA-256 |
| --- | --- |
| `Godot_v4.8-stable_win64.exe.zip` | `a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001` |
| `Godot_v4.8-stable_export_templates.tpz` | `b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78` |

1. 在项目目录旁建 `.godot-tools/`，把这两个文件下载到其中。用 PowerShell 的 `Get-FileHash` 计算各文件的 SHA-256，确认与上表一致再解压。
2. 将编辑器 ZIP 中的两个可执行文件直接解压到 `.godot-tools/`。在同一目录建立空文件 `_sc_` 启用[自包含模式](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html#self-contained-mode)。编辑器设置与缓存随工具保存在 `editor_data/`。游戏的 `user://` 仍使用游戏数据目录。
3. 将 TPZ 作为 ZIP 打开，把内部 `templates/` 的内容放到 `.godot-tools/editor_data/export_templates/4.8.stable/`。确认该目录直接包含 `version.txt` 和 Windows 导出程序。
4. 在含有 `project.godot` 的项目目录中运行以下命令。第一条应显示 `4.8.stable.official.6b1d9928d`，第二条打开编辑器。

```powershell
..\.godot-tools\Godot_v4.8-stable_win64_console.exe --version
..\.godot-tools\Godot_v4.8-stable_win64.exe --editor --path .
```

## 在独立目录导入和调试

把项目目录复制到干净的工作区，排除自动生成的 `.godot/`。按上文在项目旁准备工具。在项目目录中启动 PowerShell，执行以下命令。导入阶段需等待编辑器处理所有资源。若出现脚本解析或资源错误，先根据日志中的文件名和行号修复，再启动游戏。

```powershell
$engine = '..\.godot-tools\Godot_v4.8-stable_win64_console.exe'
& $engine --headless --path . --import
& $engine --path .
```

要查看运行中的状态，在编辑器的脚本视图点击行号旁的空白处设置断点。按 F5 启动项目并触发相应操作，在调试器查看调用栈和局部变量。使用场景面板中的远程场景树检查当前界面和节点属性。按 F8 停止。

## 导出 Windows x64 发行版

在同一 PowerShell 会话使用 [Godot 命令行导出](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html#exporting)。预设使用标准发行模板，关闭可执行文件资源改写，保留独立的 PCK 数据包。

```powershell
$build = New-Item -ItemType Directory -Force ..\.godot-tools\build
& $engine --headless --path . --export-release "Windows Desktop" "$build\GameDevStudio.exe"
if ($LASTEXITCODE -ne 0) { throw "导出失败，退出码 $LASTEXITCODE" }
& "$build\GameDevStudio.exe"
```

独立运行时，将整个 `build` 目录复制到另一位置，保留同名的 `.exe` 和 `.pck` 以及导出器生成的其他文件。在目标目录运行 `GameDevStudio.exe`。新建游戏后保存，关闭进程，重新启动并读档，核对日期、资金和继续经营的结果。
