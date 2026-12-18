import { cpSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'

const file = 'game/finance_history.lua'
const original = readFileSync(join('project', file), 'utf8')
const expression = 'self.monthMap[month].values[id] = self.monthMap[month].values[id] + value'
const line = original.split(/\r?\n/).findIndex(s => s.trim() === expression) + 1
assert(line, '未找到财务累计表达式，请核对当前源码和断点')
const work = mkdtempSync(resolve('tools/debug-'))
console.log('调试目录', work)
const source = join(work, 'project')
const dist = join(work, 'dist')

function run(executable, args, folder, expected) {
  const trace = join(folder, 'trace.txt')
  const result = spawnSync(resolve(executable), args, {
    cwd: folder,
    env: { ...process.env, APPDATA: folder, LOCALAPPDATA: folder, GDS_BREAK_LINE: String(line), GDS_TRACE: trace },
    timeout: 90000,
    windowsHide: true,
    stdio: 'inherit'
  })
  if (result.error) throw result.error
  console.log(executable, '退出码', result.status)
  const output = readFileSync(trace, 'utf8').replaceAll('\\', '/')
  console.log(output)
  assert.equal(result.status, 0)
  assert.ok(output.endsWith(file + ':' + line + ' month=12 id=loans value=-500 before=1000\nresult=' + expected + '\n'), output)
}

cpSync('project', source, { recursive: true })
renameSync(join(source, 'main.lua'), join(source, 'original_main.lua'))
for (const name of ['main.lua', 'breakpoint.lua']) {
  cpSync(join('tools/debug', name), join(source, name))
}
run('runtime/love.exe', [source], work, 500)
writeFileSync(join(source, file), original.replace(expression, expression.replace('+ value', '- value')))
const built = spawnSync(process.execPath, ['tools/build.mjs', source, dist], { stdio: 'inherit' })
if (built.error) throw built.error
assert.equal(built.status, 0)
run(join(dist, 'game_dev_studio.exe'), [], dist, 1500)
rmSync(work, { recursive: true })
