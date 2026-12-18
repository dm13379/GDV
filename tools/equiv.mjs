import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'
import { spawnSync } from 'node:child_process'
import { decode, encode } from './asm.mjs'

const hash = data => createHash('sha256').update(data).digest('hex')
const action = process.argv[2]
const manifest = 'editable/layout.json'
const dir = mkdtempSync('tools/equiv-')
let runtime

function run(mode, jobs) {
  writeFileSync(dir + '/inputs', jobs.map(j => j.path + '\t' + j.source).join('\n'))
  const proc = spawnSync(process.env.SystemRoot + '/SysWOW64/WindowsPowerShell/v1.0/powershell.exe',
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'tools/equiv/load.ps1'], {
    windowsHide: true, env: { ...process.env, GDS_EQUIV_DIR: dir, GDS_EQUIV_MODE: mode,
      GDS_EQUIV_DUMP: mode === 'experiment' ? '1' : undefined }
  })
  if (proc.error) throw proc.error
  if (!existsSync(dir + '/results')) throw Error(proc.stderr.toString())
  const lines = readFileSync(dir + '/results', 'utf8').trimEnd().split('\n')
  if (proc.status !== 0 || lines.length !== jobs.length + 1)
    throw Error('LuaJIT 比对失败 ' + lines.slice(-8).join('\n'))
  runtime = lines.shift()
  return lines.map(line => line.split('\t'))
}

function layout(module) {
  const tables = []
  module.prototypes.forEach((p, i) => p.kgc.forEach((t, j) => {
    if (t?.hash?.length > 1) tables.push([i, j, t.hash.map(([key]) => JSON.stringify(key))])
  }))
  return tables
}

// Only restore the order of identical key sets. All values come from the edited source.
function arrange(module, tables, path) {
  module.chunk = '@editable/' + path
  for (const [i, j, keys] of tables) {
    const entries = module.prototypes[i]?.kgc[j]?.hash
    if (entries?.length !== keys.length) continue
    const byKey = new Map(entries.map(pair => [JSON.stringify(pair[0]), pair]))
    if (byKey.size === keys.length && keys.every(k => byKey.has(k)))
      module.prototypes[i].kgc[j].hash = keys.map(k => byKey.get(k))
  }
  return encode(module)
}

function compile() {
  const records = JSON.parse(readFileSync(manifest, 'utf8'))
  const jobs = Object.entries(records).map(([path, record]) => ({ path, record, source: 'editable/' + path }))
  const results = run('compile', jobs)
  jobs.forEach(({ path, record }, i) => {
    if (results[i][0] !== 'compiled') throw Error(results[i][1])
    const target = 'project/' + path
    const bytes = arrange(decode(readFileSync(dir + '/' + i)), record.tables, path)
    const current = hash(readFileSync(target))
    if (current !== record.output && current !== hash(bytes)) throw Error('保护已编辑的文件 ' + target)
    record.output = hash(bytes)
    if (current !== record.output) jobs[i].bytes = bytes
  })
  for (const job of jobs) if (job.bytes) writeFileSync('project/' + job.path, job.bytes)
  writeFileSync(manifest, JSON.stringify(records) + '\n')
  console.log('预编译模块', jobs.length, '更新', jobs.filter(j => j.bytes).length)
}

function restore() {
  const files = readdirSync('baseline', { recursive: true }).filter(name => name.endsWith('.lua'))
    .map(name => name.replaceAll('\\', '/')).sort()
    .map(path => ({ path, baseline: hash(readFileSync('baseline/' + path)), status: 'missing' }))
  const roots = action ? [action + '/'] : ['tools/debug/', 'recovered/', 'vendor/without-debug/', 'vendor/repaired/', 'tools/manual/']
  const jobs = files.flatMap(file => roots.map(root => root + file.path).filter(existsSync)
    .map(source => ({ file, path: file.path, source, candidate: hash(readFileSync(source)) })))
  if (!jobs.length) throw Error('没有候选源码，请先完成源码恢复')
  const results = run(action ? 'experiment' : 'compare', jobs)
  const pending = new Map()
  jobs.forEach(({ file, path, source, candidate }, i) => {
    const [status, detail, reason] = results[i]
    if (file.status === 'equivalent') return
    if (status === 'equivalent') {
      pending.delete(file)
      delete file.reason
      delete file.firstDifferentByte
      delete file.error
      Object.assign(file, { source, candidate, status, strippedBytes: Number(detail) })
      return
    }
    if (file.status === 'missing') {
      Object.assign(file, { source, candidate, status })
      if (status === 'different') Object.assign(file, { firstDifferentByte: Number(detail), reason })
      else file.error = detail
    }
    if (!action && reason === 'constants-only' && !pending.has(file)) {
      const tables = layout(decode(readFileSync('baseline/' + path)))
      const bytes = arrange(decode(readFileSync(dir + '/' + i)), tables, path)
      const temp = dir + '/aligned-' + i
      writeFileSync(temp, bytes)
      pending.set(file, { file, path, source: temp, original: source, candidate, bytes, tables })
    }
  })
  const aligned = [...pending.values()]
  const records = existsSync(manifest) ? JSON.parse(readFileSync(manifest, 'utf8')) : {}
  if (aligned.length) run('reload', aligned).forEach(([status, detail], i) => {
    const { file, path, original, candidate, bytes, tables } = aligned[i]
    if (status !== 'equivalent') return
    const source = 'editable/' + path
    const target = 'project/' + path
    const current = hash(readFileSync(target))
    if (existsSync(source) && hash(readFileSync(source)) !== candidate) return
    if (current !== file.baseline && current !== hash(bytes)) return
    mkdirSync(dirname(source), { recursive: true })
    const content = readFileSync(original)
    if (hash(content) !== candidate) throw Error('候选已改变 ' + original)
    writeFileSync(source, content)
    writeFileSync(target, bytes)
    records[path] = { tables, output: hash(bytes) }
    delete file.firstDifferentByte
    delete file.reason
    delete file.error
    Object.assign(file, { source: original, candidate, status: 'precompile', strippedBytes: Number(detail) })
  })
  if (!action) {
    if (Object.keys(records).length) writeFileSync(manifest, JSON.stringify(records) + '\n')
    for (const file of files) {
      const target = 'project/' + file.path
      const current = hash(readFileSync(target))
      if (current === file.baseline && file.status === 'equivalent') {
        const candidate = readFileSync(file.source)
        if (hash(candidate) !== file.candidate) throw Error('候选已改变 ' + file.source)
        writeFileSync(target, candidate)
      }
      file.project = hash(readFileSync(target))
      file.origin = file.project === file.baseline ? 'bytecode'
        : file.status === 'equivalent' && file.project === file.candidate ? 'source'
        : file.status === 'precompile' ? 'compiled' : 'local-edit'
    }
  }
  const summary = Object.fromEntries(['status', 'origin', 'reason'].map(key =>
    [key, Object.fromEntries(Object.entries(Object.groupBy(files.filter(f => f[key]), f => f[key])).map(([k, v]) => [k, v.length]))]))
  writeFileSync(action ? action + '/report.json' : 'tools/equiv-report.json', JSON.stringify({ runtime, summary, files }, null, 2) + '\n')
  console.log(runtime, summary)
}

try {
  if (action === 'compile') compile()
  else restore()
} finally {
  rmSync(dir, { recursive: true })
}
