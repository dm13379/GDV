# 修复候选 Lua 源码的操作数差异

在源码恢复后依次执行 `node tools/equiv.mjs recovered`、`node tools/repair.mjs`、`node tools/equiv.mjs vendor/repaired`。第一步为不匹配的模块写入带行号的编译结果及分类报告。第二步根据原始指令序列和候选代码的行号定位有差异的表与条件表达式，输出到 `vendor/repaired/`。第三步重新编译比较。此过程不写入 `project/`。

原始 130 例操作数不同的模块中，表构造顺序会影响常量池索引。以 `engine/timers.lua` 为例，反编译器将静态字段 curReps 提到动态字段 executionTime 之前，使 TDUP 的索引从 3 变为 2。工具按差异移动静态字段组，按 TNEW 分配参数选择显式数字键。只修改静态字段的相对位置，动态表达式保持原有先后次序。条件表达式和循环的修复依据 JMP 寄存器与跳转目标的差异。

实际实验结果为 45 个模块去调试信息后完全一致，84 个仅剩常量差异，1 个仍有操作数差异（`game/workshop.lua` 的空 TDUP 模板）。修复使用反编译器的缩进和换行约定推断字段边界，不能以这些改写本身证明等价。每个模块都须经过后续完整比对才能用于工程。
