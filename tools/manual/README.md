# 从指令差异恢复 Lua 表达式

在仓库根执行 `node tools/manual/restore.mjs`。输入为 `recovered/`，输出为本目录的 `engine/` 和 `game/`，每次重建会覆盖这里的六份生成文件。实际开发请编辑 `project/`。

运行 `node tools/equiv.mjs tools/manual` 可单独比较这些候选并查看本目录的 `report.json`。首次实验使用随附 LuaJIT 2.0.5，以下五个候选在去调试信息后均与对应原件逐字节相同。

- hooks 中的两个多重赋值补齐七个 nil，使最后的上值赋值使用 USETP。
- multi_text 和 engine_licensing 的表构造保留显式 nil，恢复原件 TDUP 使用的空常量表。
- json 在低代理码点匹配分支保留空 else，恢复原件第 134 条指令 JMP 的零偏移。未匹配时不更改码点。
- map_editor 的楼层循环使用 while 和 break 恢复两条跳转，按常量池及表内键顺序调整悬浮提示和编辑模式的字段顺序。

这些写法依据原件字节码选择，无法证明原作者采用相同文本。

## 创意工坊模块

`game/workshop.lua` 的 `initModUploadData` 原型首条指令为 `TDUP 1 1`，指向空模板，随后才读取翻译函数并设置 title。用显式 nil 数组项重建该模板，原始构造表达式不可知。另按指令调整两处提示表的动态字段顺序，并调整标签键顺序。单独比较实测指令和操作数匹配，仍有一处表常量序列化顺序不同，涉及加载失败提示的 font 和 wrapWidth。应通过统一预编译流程处理该候选。
