# 独立财务源码断点与构建实验

在 standalone 根目录执行 `node tools/debug/run.mjs`。运行前先按构建说明生成可运行的工程。脚本将工程复制到 `tools/debug-随机后缀/project`，只改副本，用各自的 APPDATA 和 LOCALAPPDATA 运行两个进程。失败时保留副本、根目录或 dist 下的 trace.txt，成功后清理调试目录。

探针加载原始工程入口，接管 love.run 并推进 360 帧，沿用差分实验的时间输入 239。它创建真实财务历史，在 12 月写入贷款项 1000，再记入 -500。断点匹配 financeHistory.changeValue 函数对象和当前源码累计行，用 debug.getlocal 读取 month、id、value 和 self，记录入账前金额。开发运行应得到 500。随后脚本把该行的加法改为减法，通过 `node tools/build.mjs <副本> <新发行目录>` 重建并启动融合程序。LuaJIT 在新进程加载 game/finance_history.lua 时重新编译源码，断点应读取相同的操作数，结果应变为 1500。工具同时检查退出码、断点和计算结果。上述数字为验收预期，实际运行以验收记录为准。

如需调试其他函数，在开发副本中放置 breakpoint.lua，调用 `require("breakpoint")(目标函数, 可执行行号, 回调函数)`。回调按顺序接收源文件、行号和局部变量表，同名变量保留最后读取的值。断点关闭目标函数 JIT，在首次命中时同步执行回调并继续运行。已有调试钩子时会报错。

本实验验证插桩入口下的财务记账，未覆盖交互式调试、全部模块或未插桩发行入口。
