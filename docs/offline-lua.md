# 单机 Lua 迁移

在仓库根执行 `node tools/offline/migrate.mjs`。已有 `standalone/project` 或 `standalone/editable` 时先备份并移走，避免覆盖开发修改。迁移工具复制恢复工程 `project/`，按 `editable/layout.json` 用源码覆盖预编译模块，在临时目录完成改写。变更模块以源码交付。未变的预编译模块沿用原字节码，对应源码和编译记录保留在 `standalone/editable/`。日常修改这些模块时编辑对应源码并重新编译。

## 调用和数据边界

| 恢复工程中的入口 | 迁移后的行为 | 迁移依据 |
|---|---|---|
| `main.lua`、`load_game.lua` | 移除主循环平台回调和平台模块注册。加载 `game/mod_loader`、`game/local_mods` 和 `game/mod_environment`，保留原本地加载阶段 | [入口迁移](../tools/offline/migrate.mjs) |
| `game/achievements.lua`、`game/game.lua` 和各业务调用点 | 删除成就上报、统计与解锁逻辑。读档时暂存旧 `achievements` 值，保存时写回相同字段，开始新局时清空 | [成就迁移](../tools/offline/migration/ach.mjs) |
| `game/steam.lua`、`game/steam_envinit.lua`、`game/workshop.lua` | 提取本地加载器、模组环境与本地列表。移除订阅、上传、查询和相关回调 | [模组迁移](../tools/offline/migration/mod.mjs) |
| `game/config_saving.lua`、主菜单和存档选择页 | 无 `user_settings_local.cfg` 时读取旧 `user_settings.cfg`，之后写入单机文件。旧文件中的订阅禁用表留在原处。保留本地模组入口和缺失内容提示 | [界面与配置迁移](../tools/offline/migration/ui.mjs) |
| `localization/*_keys.lua` | 清理已删除功能的词条。控制台、历史开发者回忆、蒸汽朋克主题和咖啡蒸汽动画各有独立用途 | [本地化迁移](../tools/offline/migration/locale.mjs) |

## 本地模组与限制

`engine/extrafilesystem.lua` 的 `love.filesystem.loadMods()` 按目录发现 `mods/<目录>/files/main.lua`。发行模式从工作目录定位，开发模式从游戏源目录定位。发行材料 `mods/mod example/files/main.lua` 用 `require("extrafolder/other_file")` 显式加载子文件。保留原环境内的相对加载语义，未增加跨模组依赖排序。

`localModRegistry:getActiveModData()` 从成功加载的目录生成单元素名称记录。`findMissingMods` 按目录名匹配本地记录，带第二项外部 ID 的旧记录即使同名也报告缺失。提示无法恢复外部内容。旧成就字段保留的是解码后的数据，不保证序列化字节相同。以上记录代码路径和设计边界，实际兼容性以运行报告为准。
