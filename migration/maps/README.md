# 原生地图内容

在仓库根执行 `standalone/node.exe migration/maps/convert.mjs`。转换器读取六张 zlib 压缩的地图和 `standalone/editable/game/buildings/` 的建筑数据表。它根据 `office_building_inserter.lua` 旋转建筑、墙、屋顶及对象，将结果写到 `godot/sim/office/maps/`。迁移时，转换器调用 32 位 Windows PowerShell 和独立工程中随附的 lua51.dll，按 officeBuilding:setTileIndexes 的索引表遍历顺序导出地块。该顺序影响就近放置物件时的起点和同距离选择。Godot 运行和导出直接使用地图脚本的 `DATA` 常量。

地图按每格 48 像素排列。`tiles` 用十进制字符串存储 `y * (width + 1) + x` 索引，其余地块使用 `baseTileType`。`prefabs` 中各建筑的 `tiles` 和 `objects` 已转成绝对格坐标，`roofObjects` 为绝对像素坐标。`walls` 按上右下左记录墙类型，方向值依次为 1、2、4、8。`expandable` 沿用原始方向键。`decorationObjects` 使用格坐标，`decorationEntities` 使用像素坐标。`playerOwned` 标记初始办公楼，`main` 标记主门。建筑边界墙由模拟层按建筑外沿计算。

转换器只解析这些地图用到的数据字段，遇到未知编码或预制件就终止。若新增建筑涉及其他多格物件，应同步更新转换器中旋转原点的偏移规则。转换输出列出各图的建筑数和初始办公室格数、物件数。它们只反映转换结果，实际渲染、寻路与经营规则由独立验收验证。
