import { cpSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'

const file = 'engine/vector.lua'
const original = readFileSync(join('project', file), 'utf8')
const expression = 'a.x = a.x + b.x'
const line = original.split(/\r?\n/).findIndex(s => s.trim() === expression) + 1
assert(line, '请先通过 equiv 提升手工恢复的 vector.lua')
const work = mkdtempSync('tools/debug-')
const source = join(work, 'project')
const dist = join(work, 'dist')

function run(executable, args, folder, x) {
  writeFileSync(join(folder, 'steam_appid.txt'), '773580')
  const result = spawnSync(resolve(executable), args, {
    cwd: folder,
    env: { ...process.env, APPDATA: resolve(folder), LOCALAPPDATA: resolve(folder), GDS_BREAK_LINE: String(line) },
    timeout: 90000,
    windowsHide: true
  })
  if (result.error) throw result.error
  const trace = readFileSync(join(folder, 'trace.txt'), 'utf8')
  console.log(executable, trace)
  assert.equal(result.status, 0, trace)
  const expected = 'engine/vector.lua:' + line + ' a=(7,11) b=(3,5)\nresult=(' + x + ',16) same=true\n'
  assert.ok(trace.replaceAll('\\', '/').endsWith(expected), trace)
}

cpSync('project', source, { recursive: true })
for (const name of ['conf.lua', 'main.lua', 'breakpoint.lua']) {
  cpSync(join('tools/debug/probe', name), join(source, name))
}
run('runtime/love.exe', [resolve(source)], work, 10)
writeFileSync(join(source, file), original.replace(expression, 'a.x = a.x - b.x'))
const built = spawnSync(process.execPath, ['tools/pack.mjs', 'build', source, dist], { stdio: 'inherit' })
if (built.error) throw built.error
assert.equal(built.status, 0)
run(join(dist, 'game_dev_studio.exe'), [], dist, 4)
rmSync(work, { recursive: true })
