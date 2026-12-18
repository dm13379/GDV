import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const externalMods = {
  chinese: '外部模组',
  french: 'Mods externes',
  german: 'Externe Mods',
  russian: 'Внешние моды'
}

export function migrate(root) {
  for (const [language, label] of Object.entries(externalMods)) {
    const file = join(root, 'localization', language + '_keys.lua')
    const source = readFileSync(file, 'utf8')
    const updated = source
      .replace(/^\tWORKSHOP_CONSOLE_DESC = /m, '\tCONSOLE_DESC = ')
      .replace(/^\tWORKSHOP_MODS = ".*",/m, `\tEXTERNAL_MODS = "${label}",`)
      .replace(/^\t(?:WORKSHOP_\w+|STEAM_WORKSHOP|MY_MOD|NO_MOD_TITLE) = ".*",\r?\n/gm, '')
    if (!updated.includes('\tCONSOLE_DESC = ') || !updated.includes('\tEXTERNAL_MODS = ') ||
        /^\t(?:WORKSHOP_\w+|STEAM_WORKSHOP|MY_MOD|NO_MOD_TITLE) = /m.test(updated))
      throw Error(`无法迁移模组和控制台词条 ${file}`)
    writeFileSync(file, updated)
  }
}
