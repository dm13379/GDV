# 旧档与本地扩展

在 standalone 中执行 `./node.exe tools/compat/run.mjs`。可追加一项参数，指向包含 savegames 子目录的旧配置目录，默认值为 `%APPDATA%/game_dev_studio`。仅使用可信数据和随附示例 Mod。工具读取本地旧档，独立工程和发行版无需原始安装程序。

每份 .gds 在单独进程中使用独立的 APPDATA 和 LOCALAPPDATA。工具复制正文、同名预览、user_settings.cfg、sound.cfg 和 gamedata.gdsd，保留原始文件。加载入口先校验写目录，再把副本写入隔离的游戏文件系统。工具不复制订阅缓存、云同步记录和第三方代码。结束时核对输入与副本 SHA-256，清理临时目录。异常强制终止可能在 reports/compat-* 留下私人副本。不要公开副本或未经检查的错误日志。

## 旧格式调查

在本机用独立 love.exe 和原工程 engine/bitser.lua 解码 LZ4 后观察到下列结果。哈希前缀对应 reports/compat.json 的输入 SHA-256，数字为读档前记录。完整读档与界面行为由上述命令验证。

| 输入 | 模式 | 资金 | 员工 | 游戏时间 | 预览 |
| --- | --- | ---: | ---: | ---: | --- |
| B98CAF99502A | freeplay | 400000 | 8 | 5289.8708674 | 两条扩展记录 |
| 1638F815461B | freeplay | 约 2754063358.6444 | 71 | 6333.444334 | 无 |

两份正文均含 achievements 表。旧版 game/achievements.lua 保存 progress。迁移版保留旧记录，不向外部服务提交。游戏题材 steampunk 属于正常经营数据。user_settings.cfg 含 workshop.disabledMods，游戏首次读取旧设置后转用 user_settings_local.cfg，旧文件保留。steam_autocloud.vdf 属于同步元数据。

旧版 game/workshop.lua 用名称记录本地扩展，用名称和数字 ID 记录订阅。第一份预览各有一条。数字 ID 无法由同名本地文件夹满足。第二份没有预览，无法据此判断缺失扩展。旧档依赖的外部素材、脚本或注册对象无法从存档恢复。请保留原档，缺失依赖时勿覆盖原档。

## 验证边界

工具让 load_game.lua 自动发现工作目录下 mods/mod example，检查目录登记以及 extrafolder/other_file.lua 先于入口末尾输出。示例只打印消息，覆盖相对 require 和执行顺序，不代表第三方模组之间的依赖或经营规则。工具调用 SaveGameSelectionButton 的 setFile 和 verifyActiveMods，检查缺少数字 ID 对应内容时弹出警告。关闭警告后，仅在隔离副本中直接调用 game.load，比较模式、难度、资金、员工数、时间、旧成就进度及可用预览，再回主菜单退出。此实验没有将缺失内容补齐，也无法证明长期游玩稳定。报告中 status 为 0、unchanged 为 true 且 trace 以 complete 结束才代表该输入通过。
