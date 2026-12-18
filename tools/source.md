# LuaJIT 候选源码

在 Windows 工作区根目录完成解包后运行 `node tools/source.mjs`。命令重新生成 `recovered/` 和 `vendor/without-debug/` 中与 `baseline/` 同名的 Lua 文件。修改游戏时请使用 `project/`，候选目录中的同名修改会被覆盖。

工具使用 [marsinator358 的 Mar_24_2024 通用发行版](https://github.com/marsinator358/luajit-decompiler-v2/releases/tag/Mar_24_2024)，可执行文件和 MIT 许可随附于 `vendor/`。脚本在运行前核对 GitHub 发行资产的 SHA-256。该标签下的二进制自报编译日期为 2026 年 5 月 14 日，复现时以散列为准。

本次发行包包含 1179 个 Lua 文件。默认模式利用局部变量等调试信息，第二次使用 `-i` 让反编译器自行推断变量。两次各产生 1179 个候选文件。优先采用保留调试信息的结果，另一组用于比较编译差异。两组均为自动生成，无法据此认定表达式、控制流、局部变量作用域或行号与作者源码相同。是否采用由后续编译比对决定。
