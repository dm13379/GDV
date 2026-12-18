import { copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { migrate as achievements } from './migration/ach.mjs'
import { migrate as mods } from './migration/mod.mjs'
import { migrate as ui } from './migration/ui.mjs'
import { migrate as locales } from './migration/locale.mjs'

function entrypoints(root) {
  const main = join(root, 'main.lua')
  const load = join(root, 'load_game.lua')
  const update = readFileSync(main, 'utf8')
  const callbacks = /^\tif steam then\r?\n\t\tsteam\.RunCallbacks\(\)\r?\n\tend\r?\n\r?\n/m
  if (!callbacks.test(update)) throw Error('main.lua 的回调结构与恢复基线不同')
  writeFileSync(main, update.replace(callbacks, ''))

  const modules = readFileSync(load, 'utf8')
  const imports = /^require\("game\/steam"\)(\r?\n)require\("game\/achievements"\)\1require\("game\/workshop"\)$/m
  const environment = 'require("game/steam_envinit")'
  if (!imports.test(modules) || !modules.includes(environment))
    throw Error('load_game.lua 的模块顺序与恢复基线不同')
  writeFileSync(load, modules
    .replace(imports, 'require("game/mod_loader")$1require("game/local_mods")')
    .replace(environment, 'require("game/mod_environment")'))
}

for (const name of ['project', 'editable']) {
  if (existsSync('standalone/' + name)) throw Error('请先备份并移走 standalone/' + name)
}

mkdirSync('standalone', { recursive: true })
const stage = mkdtempSync(resolve('standalone/.migration-'))
const root = join(stage, 'project')
const editable = join(stage, 'editable')
try {
  cpSync('project', root, { recursive: true })
  const layout = JSON.parse(readFileSync('editable/layout.json', 'utf8'))
  for (const path of Object.keys(layout)) copyFileSync('editable/' + path, join(root, path))

  entrypoints(root)
  achievements(root)
  mods(root)
  ui(root)
  locales(root)

  // 旧布局按原型和常量编号索引，变更后的模块直接使用迁移源码。
  mkdirSync(editable)
  for (const path of Object.keys(layout)) {
    const file = join(root, path)
    if (!existsSync(file) || !readFileSync(file).equals(readFileSync('editable/' + path))) {
      delete layout[path]
      continue
    }
    const source = join(editable, path)
    mkdirSync(dirname(source), { recursive: true })
    renameSync(file, source)
    copyFileSync('project/' + path, file)
  }
  writeFileSync(join(editable, 'layout.json'), JSON.stringify(layout))
  renameSync(root, 'standalone/project')
  renameSync(editable, 'standalone/editable')
  console.log('单机工程已生成，保留预编译模块数', Object.keys(layout).length)
} finally {
  rmSync(stage, { recursive: true })
}
