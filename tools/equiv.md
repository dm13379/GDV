# 从候选源码生成可运行工程

在仓库根执行。解包后按顺序运行以下命令。

```powershell
node tools/source.mjs
node tools/equiv.mjs recovered
node tools/repair.mjs
node tools/manual/restore.mjs
node tools/equiv.mjs
```

带候选目录参数的比对只写入该目录。程序产生 report.json，并给每个编译后不同的模块写入 .original、.compiled 和 .debug，依次是发行模块和候选模块去除调试信息后的转储，以及保留调试信息的候选转储。repair.mjs 读取这些结果来定位指令和表字面量。

最后一条命令通过 32 位 Windows PowerShell 和 runtime/lua51.dll 编译候选，不执行游戏逻辑。工具按模块比较 LuaJIT 2.0.5 的 string.dump(fn, true)，确认剥离调试信息的标记后才比较完整字节串。tools/equiv-report.json 记录候选路径、输入及输出 SHA-256、结果分类和第一个不同字节的位置（从 1 起）。当多个候选均未通过时，保留首个候选的差异。

- equivalent 对应 project/ 中可直接修改的 Lua 源码。
- precompile 对应 editable/ 中的 Lua 源码。部分表模板在源码直接加载与发行字节码重新加载时，散列键顺序存在差异，可能改变 pairs 的遍历顺序。工具只在原型和常量索引相同且键集合完全相同时按发行顺序重排键值对，值来自新编译的源码。工具用 LuaJIT 重新加载修正后的字节码，只有再次转储与发行模块完全相同才写入 project/。editable/layout.json 保存键次序和生成文件哈希。编辑后运行 `node tools/equiv.mjs compile`，保留新调试信息并重编到 project/，再启动或构建。增加或删除键时保留新表的编译顺序。该命令允许逻辑变化，不执行等价筛选。
- different、missing 或 compile-error 的模块保留发行字节码。local-edit 表示工程已有独立修改，比对结果不适用于这些修改。

完整恢复从干净解包开始。不要在开发中重复解包，也不要直接编辑预编译生成的文件。已修改的生成文件会阻止预编译命令覆盖。源码行号、调试路径、局部变量名、堆栈及读取调试元数据的行为可能变化。字节串相等不证明游戏运行时交互、动态加载路径、跨进程迭代顺序或外部系统行为等价。
