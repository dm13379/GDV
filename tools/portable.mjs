import { execFileSync } from 'node:child_process'
import { cpSync, existsSync, renameSync, mkdtempSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { join, relative, resolve } from 'node:path'

process.chdir(fileURLToPath(new URL('../', import.meta.url)))
const target = resolve(process.argv[2] ?? 'portable')
const name = relative('.', target)
if (!name || name.includes('/') || name.includes('\\') || name === '..' || existsSync(target))
  throw Error('请指定工作区内新的一级目录')

execFileSync('pwsh', ['-NoProfile', '-File', 'tools/run.ps1', 'setup'], { stdio: 'inherit' })
const stage = mkdtempSync('runtime-lab/portable-')
function copy(source, destination = source) {
  cpSync(source, join(stage, destination), { recursive: true })
}
for (const path of ['project', 'tools/pack.mjs', 'tools/debug.mjs', 'tools/debug/probe',
  'editable', 'tools/equiv', 'tools/equiv.mjs', 'tools/asm.mjs',
  'runtime/love.exe', 'runtime/license.txt', 'runtime/mods', 'runtime/mods_staging']) copy(path)
for (const dll of ['love', 'lua51', 'mpg123', 'msvcp140', 'OpenAL32', 'SDL2', 'steam_api'])
  copy('runtime/' + dll + '.dll')
copy('runtime-lab/developer/love.exe', 'runtime/developer.exe')
copy('runtime-lab/developer/msvcr120.dll', 'runtime/msvcr120.dll')
copy('runtime-lab/developer/license.txt', 'developer-license.txt')
copy('tools/portable.md', 'README.md')
renameSync(stage, target)
console.log(target)
