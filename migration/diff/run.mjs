import { spawnSync } from 'node:child_process'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../../', import.meta.url))
const project = join(root, 'godot')
const engine = process.env.GODOT || join(root, '.godot-tools', 'Godot_v4.8-stable_win64_console.exe')
const baseline = join(root, 'migration', 'baseline')
const runs = join(root, '.godot-tools', 'replays')
mkdirSync(runs, { recursive: true })
const output = mkdtempSync(join(runs, 'run-'))
console.log(`本次轨迹保存在 ${output}`)

function replay(path, group, phase) {
  const folder = join(output, group)
  mkdirSync(folder, { recursive: true })
  const result = spawnSync(engine, [
    '--headless', '--path', path, '--log-file', join(folder, phase + '.log'),
    '--script', 'res://verification/replay.gd', '--', folder, phase, baseline,
  ], { encoding: 'utf8' })
  if (result.error) throw result.error
  const { stdout, stderr, status } = result
  console.log(`[${group}/${phase}] exit=${status}`)
  process.stdout.write(stdout)
  process.stderr.write(stderr)
  const complete = !stderr.trim() && stdout.includes('REPLAY_DONE') && [0, 1].includes(status)
  if (!complete) console.error(`${group}/${phase} 未正常完成，检查 Godot 日志。`)
  return { complete, status, stdout }
}

function checkInterestControl(original) {
  const copy = join(output, 'godot')
  cpSync(project, copy, { recursive: true })
  const file = join(copy, 'sim', 'finance.gd')
  const source = readFileSync(file, 'utf8')
  const rate = /^const LOAN_INTEREST_RATE: float = 0\.006666666666666666(?=[ \t]*$)/m
  if (!rate.test(source)) throw new Error('贷款利率定义已改变，请核对负对照与生产公式。')
  writeFileSync(file, source.replace(rate, '$& * 2'))
  const control = replay(copy, 'control', 'save')
  const mismatch = /month\[1\]/
  const detected = original.complete && !mismatch.test(original.stdout)
    && control.complete && control.status === 1 && mismatch.test(control.stdout)
  if (detected) console.log('贷款利率翻倍后新增 month[1] 差异。')
  else console.error('未能单独定位贷款利率变异导致的第二次月结差异。')
  return detected
}

const save = replay(project, 'actual', 'save')
const restart = replay(project, 'actual', 'restart')
const controlOK = !process.argv.includes('--control') || checkInterestControl(save)
if (!controlOK || !save.complete || !restart.complete || save.status !== 0 || restart.status !== 0) {
  process.exitCode = 1
}
