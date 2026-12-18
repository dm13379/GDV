# 协作约定

本轮按 [单机迁移计划](PLAN.md) 分工。保留根目录发行件、恢复源码、资源、运行库及历史报告。各负责人仅写各自的 `tools/offline/` 子任务文件、对应文档和隔离实验目录。构建负责人集成 `standalone/`，验收负责人统一更新 STATE.md。仅使用工作区内的用户数据副本开展实验。仓库无远端，仅本地提交。

## 历史恢复目录

遵循 task.md、用户 AGENTS.md 和 PLAN.md。根目录发行件只读。Node.js 可用。各工具以仓库根为工作目录，路径保持原包大小写。baseline/ 为原包，project/ 为可编辑工程，recovered/ 为候选源码，runtime/love.exe 为去包运行器，dist/game_dev_studio.exe 为构建结果。禁止将候选源码直接视为原始源码。各负责人仅暂存自己的文件。
