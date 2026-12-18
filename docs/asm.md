# LuaJIT v1 汇编编辑

用 Node.js 26 从仓库根执行。解包后运行以下命令。

```powershell
node tools/asm.mjs export
node tools/asm.mjs check
```

第一条将基线中的每个模块导出到 `assembly/<原相对路径>.json`，保留已有编辑。第二条只在内存中从基线重新生成 JSON 并回编。两个命令都逐字节比较整个模块，包括调试数据和常量表顺序，首个差异会报告文件名。首次导出实测 1179 个模块一致。该结果只证明基线与其自动生成的汇编往返无损，不检查当前磁盘上的编辑，也不证明修改后的程序行为。

## 例子

原件 `conf.lua` 第一个函数原型的第十条指令为 `["KSHORT",2,1280]`。下一条 `["TSETS",2,1,7]` 将寄存器 2 写入窗口的 `width` 字段。在 `assembly/conf.lua.json` 将该立即数改为 1366，即可改变此处的默认宽度赋值。运行时后续设置仍可能覆盖初始配置。

```powershell
node tools/asm.mjs apply conf.lua
node tools/pack.mjs build
```

`apply` 对编辑结果做编码、解码和结构比较，只允许用基线中已有的模块路径写入 `project/`。目标与输出相同时直接返回。目标与原件不同时拒绝覆盖，包括已提升成 Lua 源码的文件。再次调整时应先保留已有工作，再自行将目标恢复为基线版本。请单独保存已编辑的 JSON，生成目录默认不进版本库。

## 字段与约束

- `chunk` 记录原始块名。`prototypes` 保持子函数在前的序列化顺序。`params` 和 `frame` 是固定参数数与栈帧大小。`upvalues` 保存 16 位捕获描述符。
- `instructions` 使用操作码名和无符号原始字段 A、D 或 A、B、C。KSHORT 按 16 位补码读，跳转相对下一条指令的偏移为 D 减 32768。
- `kgc` 按文件存储顺序排列，索引 i 对应 `kgc.at(-1-i)`。`child` 表示从已读取的原型栈中取出子函数。`array` 含下标零的槽，`hash` 保留键值对顺序。二进制字符串用 `hex` 记录。`cdata` 用类型码和原始 32 位字记录。
- `numbers` 从零顺序索引，普通整数是有符号 32 位值，浮点使用 `double`，不能用 JSON 数字无损表示的值保留小端 `bits`。
- `debug.lines` 按指令排列绝对行号。`debug.locals` 依次记录变量名、起始位置和结束位置。循环内部变量名 1 至 6 分别表示索引、上限、步长、生成器、状态和控制变量。
- 工具支持本发行版的小端格式，不负责寄存器分配、控制流合法性或跳转重定位。插删指令时须同时维护跳转、常量引用、行号及变量范围。运行前检查所改指令，非法字节码可能使运行时崩溃。仅载入可信文件。

格式依据为 LuaJIT 2.0 分支的 [指令定义](https://github.com/LuaJIT/LuaJIT/blob/v2.0/src/lj_bc.h)、[写入格式](https://github.com/LuaJIT/LuaJIT/blob/v2.0/src/lj_bcwrite.c) 和 [调试名称表](https://github.com/LuaJIT/LuaJIT/blob/v2.0/src/lj_debug.h)。
