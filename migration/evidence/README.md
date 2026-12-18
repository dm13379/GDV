# 复现实测

在仓库根执行。准备方式见 [引擎说明](../../godot/ENGINE.md)。先从单机工程采集到新目录。采集器自动核对旧基线，生成的轨迹仍需人工审查，只有经确认的原版输入和观测才可同步到 `migration/baseline` 和 `godot/verification`。

```powershell
$engine = "$PWD/.godot-tools/Godot_v4.8-stable_win64_console.exe"
$work = "$PWD/.godot-tools/verify-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $work, "$work/build", "$work/long"
$env:APPDATA = $work
node migration/model/discover.mjs 'NEW_MONTH|CHANGED_LOAN'
node migration/baseline/capture.mjs "$work/original" --projects
node migration/baseline/capture.mjs "$work/visual" --screens
node migration/diff/run.mjs --control
robocopy godot "$work/solo" /E /XD .godot
& $engine --headless --path "$work/solo" --import
& $engine --path "$work/solo" --script "$PWD/migration/diff/ui_flow.gd" -- "$work/screens"
& $engine --headless --path "$work/solo" --script "$PWD/migration/diff/long_run.gd" -- "$work/long"
& $engine --headless --path "$work/solo" --export-release "Windows Desktop" "$work/build/GameDevStudio.exe"
& "$work/build/GameDevStudio.exe" --quit-after 90 --log-file "$work/release.log"
```

检查每项退出码和日志。Godot 导入即使脚本解析失败也可能返回 0。差分器分别执行保存、第二进程恢复及隔离变异。前两项应零差异，最后一项须发现第二次结息变化。进程恢复比较续玩轨迹、平台逐日记录与状态快照。与单机基线比较时按事件类别报告首处差异，报告项数不等于错误原因数。

单机重新采集可能改变随机序列。实测两次采集的第 100 天媒体曝光抽样分别为 91.918 和 12.413，同日市场游戏评分分别为 6 和 9。请整组保留同次采集的输入和结果，避免交叉拼接。仓库使用 `--projects` 生成的全套 JSON，画面由 `--screens` 单独采集。

图形路径实例化主场景，按可见标题触发按钮的 pressed 信号，以窗口输入事件传递键盘操作。检查工作室名、倍速、暂停、借还款和读档后余额。此方法覆盖按钮事件处理，不检验鼠标命中位置。单机截图由独立采集器生成，两端操作节奏和采样时刻不同，不能据此作逐像素相等的结论。

长期模拟以自由模式、种子 1988、24 Hz 和 0.75 日每秒运行，贷款 5 万。逐笔核对资金余额和月结。首年末保存并恢复，原会话和恢复会话继续两年，检查时钟、资金、随机状态、弹窗及财务历史。此场景只衡量该配置下的内部一致性。
