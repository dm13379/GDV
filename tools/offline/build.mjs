import { execFileSync } from 'node:child_process'
import { cpSync, existsSync, mkdirSync, mkdtempSync, renameSync, writeFileSync, readdirSync } from 'node:fs'
import { resolve } from 'node:path'

process.chdir(resolve(import.meta.dirname, '../..'))
if (process.version !== 'v26.15.1' || process.arch !== 'x64' || process.platform !== 'win32')
  throw Error('请使用与随附许可对应的 Windows x64 Node.js v26.15.1')
const out = resolve('standalone')
if (existsSync(out)) {
  const previous = mkdtempSync('standalone-backup-')
  renameSync(out, previous + '/standalone')
  console.log('旧工程已保留在', previous)
}
for (const stage of ['engine', 'migrate'])
  execFileSync(process.execPath, ['tools/offline/' + stage + '.mjs'], { stdio: 'inherit' })

function copy(src, dest = src) {
  cpSync(src, out + '/' + dest, { recursive: true })
}
copy(process.execPath, 'node.exe')
copy('tools/offline/node-LICENSE.txt', 'node-LICENSE.txt')
copy('docs/offline-build.md', 'README.md')
copy('tools/offline/dev', 'tools')
for (const tool of ['audit', 'compat', 'debug', 'diff'])
  copy('tools/offline/' + tool, 'tools/' + tool)
for (const tool of ['asm.mjs', 'equiv.mjs', 'equiv']) copy('tools/' + tool)
writeFileSync(out + '/tools/runtime.json', JSON.stringify(readdirSync(out + '/runtime').sort()) + '\n')
copy('mods/mod example', 'runtime/mods/mod example')
mkdirSync(out + '/reports', { recursive: true })
execFileSync(out + '/node.exe', ['tools/build.mjs'], { cwd: out, stdio: 'inherit' })
