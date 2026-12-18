import { readFileSync, unlinkSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

export function migrate(root) {
  function edit(name, replacements) {
    const file = join(root, 'game', name)
    let source = readFileSync(file, 'utf8')
    for (const [pattern, replacement] of replacements) {
      const updated = source.replace(pattern, replacement)
      if (updated === source) throw new Error(`${name} 未找到待迁移内容 ${pattern}`)
      source = updated
    }
    writeFileSync(file, source)
  }

  unlinkSync(join(root, 'game/gui/main_menu/open_workshop_button.lua'))
  edit('gui/gui.lua', [
    [/^if steam then\r?\n(?:\trequire\("game\/gui\/workshop\/\w+"\)\r?\n)+end\r?\n\r?\n/m, ''],
    [/^require\("game\/gui\/main_menu\/open_workshop_button"\)\r?\n/m, '']
  ])
  edit('menus/main_menu.lua', [
    [/(function mainMenu:createModMenu\(\)\s+local frame = gui.create\("Frame"\)\s+)frame:setSize\(300, 210\)/, '$1frame:setSize(300, 175)'],
    [/\tlocal workButton = gui.create\("OpenWorkshopButton", frame\)[\s\S]*?(?=\tlocal localMods = gui.create)/, ''],
    ['localMods:setPos(workButton.x, workButton.y + workButton.h + _S(5))', 'localMods:setPos(_S(5), _S(35))']
  ])
  edit('gui/main_menu/console_checkbox.lua', [['WORKSHOP_CONSOLE_DESC', 'CONSOLE_DESC']])
  edit('gui/main_menu/save_game_selection_button.lua', [
    ['workshop:findMissingMods', 'localModRegistry:findMissingMods'],
    [/workshopMods/g, 'externalMods'],
    ['"WORKSHOP_MODS", "Workshop Mods"', '"EXTERNAL_MODS", "External Mods"']
  ])
  edit('config_saving.lua', [
    [/^if steam then\r?\n\tconfigLoader:associateSaving\("workshop"[\s\S]*?^end\r?\n\r?\n/m, ''],
    [/^if steam then\r?\n\tsaveList\.workshop = \{\s+"disabledMods"\s+\}\s+end\r?\n\r?\n/m, ''],
    ['game.USER_PREFERENCES_FILE = "user_settings.cfg"', 'game.USER_PREFERENCES_FILE = "user_settings_local.cfg"'],
    ['if not configLoader:readFile(game.USER_PREFERENCES_FILE) then',
      'local file = love.filesystem.exists(game.USER_PREFERENCES_FILE) and game.USER_PREFERENCES_FILE or "user_settings.cfg"\n\n\tif not configLoader:readFile(file) then']
  ])
}
