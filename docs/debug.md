# 源码断点与编辑实验

先解包并执行 `node tools/equiv.mjs`。确认 `project/engine/vector.lua` 已提升，再从仓库根执行 `node tools/debug.mjs`。实验依赖 Windows、Node.js 和随包运行库。在隔离工作目录中写入游戏的 `steam_appid.txt`，并将 APPDATA、LOCALAPPDATA 指向该目录。

`tools/debug/engine/vector.lua` 由人工根据发行字节码的运算、表构造、元方法和局部变量信息重建。原型中随包 LuaJIT 2.0.5 对该源码与原模块去除调试信息后均生成 463 字节，逐字节一致。源码排版和行号由恢复者确定。

实验复制工程，替换副本的启动入口和配置，用 `runtime/love.exe` 直接加载向量模块。在加法执行前，行钩子通过函数对象和行号定位断点，用 `debug.getlocal` 读取两个操作数。工具随后仅在副本中把横坐标相加改为相减，经 `tools/pack.mjs build` 生成融合程序并运行。原型两次观察分别为

```text
@engine/vector.lua:4 a=(7,11) b=(3,5)
result=(10,16) same=true

@engine/vector.lua:4 a=(7,11) b=(3,5)
result=(4,16) same=true
```

`same=true` 表示运算返回被修改的左操作数。脚本要求断点、两个操作数、结果及对象身份全部符合预期。成功时自动清理临时副本，失败时保留 `tools/debug-随机后缀` 下的现场，查看根目录和 `dist` 中的 `trace.txt`。

要检查其他源码函数，将 `tools/debug/probe/breakpoint.lua` 复制到独立开发副本根目录，在调用目标函数前用 `require("breakpoint")(目标函数, 可执行行号, 回调函数)` 注册一次断点。回调按顺序接收源文件、行号和以变量名为键的局部变量表，同名变量保留最后读取的值。回调同步执行，随后程序继续运行。工具关闭该函数的 JIT 编译，适合隔离的调试进程。行号以当前源码为准。

该实验验证单个真实引擎模块的修改和重建。启动探针不加载完整游戏，结果不能证明游戏其他系统或完整发行入口行为等价。
