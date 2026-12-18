# Godot 重写协作约定

共同遵循用户提供的 AGENTS.md、[任务书](task.md) 与[计划](PLAN.md)。只在工作区内操作。原始发行件、恢复工程、`standalone/` 和既有报告只读。旧工程以同路径 `editable/` 源码优先，运行和变异实验使用隔离副本及独立用户目录。

| 负责人 | 写入范围与交接内容 |
| --- | --- |
| engine | `.godot-tools/`、根忽略规则和 `godot/ENGINE.md`，提供已核对的引擎与模板路径 |
| baseline | `migration/baseline/`，提供真实输入和独立观测 |
| model | `migration/model/`，关联功能、契约与证据 |
| prototype | `migration/experiments/`，记录方案选择和实测数据 |
| 领域与集成负责人 | 分别认领 `godot/` 中互不重叠的实现文件与差分工具，明确接口、数据所有者和验收场景 |
| 唯一验收代理 | 汇总运行证据、首次分歧及结论，更新 [STATE.md](STATE.md) |

各负责人仅本地提交认领文件。正式工程独立运行，旧栈只用于迁移与对照。下方约定属于历史任务。

---

# 协作约定

本轮按 [单机迁移计划](PLAN.md) 分工。保留根目录发行件、恢复源码、资源、运行库及历史报告。各负责人仅写各自的 `tools/offline/` 子任务文件、对应文档和隔离实验目录。构建负责人集成 `standalone/`，验收负责人统一更新 STATE.md。仅使用工作区内的用户数据副本开展实验。仓库无远端，仅本地提交。

## 历史恢复目录

遵循 task.md、用户 AGENTS.md 和 PLAN.md。根目录发行件只读。Node.js 可用。各工具以仓库根为工作目录，路径保持原包大小写。baseline/ 为原包，project/ 为可编辑工程，recovered/ 为候选源码，runtime/love.exe 为去包运行器，dist/game_dev_studio.exe 为构建结果。禁止将候选源码直接视为原始源码。各负责人仅暂存自己的文件。
