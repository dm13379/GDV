import { createHash } from 'node:crypto'
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { crc32, inflateRawSync } from 'node:zlib'

const original = process.argv[2] === '--original'
const game = 'game_dev_studio.exe'
const report = { original, files: 0, bytecode: 0, source: 0, images: [], markers: [], violations: [] }
const hash = data => createHash('sha256').update(data).digest('hex')

// Read both standard and delay-load directories, using the image's section map.
function inspectPE(path, data) {
  const u32 = n => data.readUInt32LE(n)
  const u16 = n => data.readUInt16LE(n)
  const pe = u32(60)
  const opt = pe + 24
  if (u16(0) !== 0x5a4d || u32(pe) !== 0x4550 || ![267, 523].includes(u16(opt))) throw Error(path)
  const wide = u16(opt) === 523
  const dirs = opt + (wide ? 112 : 96)
  function offset(rva) {
    for (let i = 0; i < u16(pe + 6); i++) {
      const section = opt + u16(pe + 20) + i * 40
      const position = rva - u32(section + 12)
      if (position >= 0 && position < u32(section + 16)) return u32(section + 20) + position
    }
    throw Error(path + ' invalid RVA ' + rva)
  }
  function names(delay) {
    const index = delay ? 13 : 1
    if (u32(dirs - 4) <= index || !u32(dirs + index * 8)) return []
    const result = []
    let pos = offset(u32(dirs + index * 8))
    while (u32(pos + (delay ? 4 : 12))) {
      let rva = u32(pos + (delay ? 4 : 12))
      if (delay && !(u32(pos) & 1)) rva -= wide ? Number(data.readBigUInt64LE(opt + 24)) : u32(opt + 28)
      const start = offset(rva)
      const end = data.indexOf(0, start)
      if (end < 0) throw Error(path + ' invalid import')
      result.push(data.toString('latin1', start, end))
      pos += delay ? 32 : 20
    }
    return result
  }
  const image = { path, sha256: hash(data), machine: u16(pe + 4), imports: names(false), delay: names(true) }
  report.images.push(image)
  for (const dll of [...image.imports, ...image.delay])
    if (/steam|gameoverlayrenderer/i.test(dll)) report.violations.push({ path, dll })
}

function scan(path, data) {
  report.files++
  if (path.endsWith('.lua')) {
    if (data.toString('latin1', 0, 3) === '\x1bLJ') report.bytecode++
    else report.source++
  }
  const pattern = /steam|workshop|773580|gameoverlayrenderer/ig
  const hits = new Set()
  for (const raw of [path, data.toString('latin1')]) {
    for (const match of raw.matchAll(pattern)) {
      const i = match.index
      hits.add(raw.slice(Math.max(0, i - 22), i + match[0].length + 24).replace(/[^ -~]/g, ' '))
    }
  }
  if (hits.size) {
    report.markers.push({ path, hits: [...hits] })
    if (!path.startsWith('tools/audit/') && [...hits].some(value =>
      /steam_api|steamclient|steam_appid|steamcommunity|gameoverlayrenderer|steam\.RunCallbacks|steam:\/\/|773580/i.test(value)))
      report.violations.push({ path, reason: 'platform reference' })
  }
}

// The appended ZIP uses offsets relative to the start of the archive.
function inspectGame(path, data) {
  const end = data.length - 22
  const central = end - data.readUInt32LE(end + 12)
  const prefix = central - data.readUInt32LE(end + 16)
  if (data.readUInt32LE(end) !== 0x06054b50) throw Error('Missing ZIP')
  scan(path, data.subarray(0, prefix))
  report.host = hash(data.subarray(0, prefix))
  let record = central
  const entries = new Set()
  while (record < end) {
    const dir = data.subarray(record)
    const local = data.subarray(prefix + dir.readUInt32LE(42))
    const name = dir.toString('utf8', 46, 46 + dir.readUInt16LE(28))
    const start = 30 + local.readUInt16LE(26) + local.readUInt16LE(28)
    const method = dir.readUInt16LE(10)
    if (dir.readUInt32LE() !== 0x02014b50 || local.readUInt32LE() !== 0x04034b50 ||
        entries.has(name) || ![0,8].includes(method) ||
        local.toString('utf8', 30, 30 + local.readUInt16LE(26)) !== name) throw Error(name)
    entries.add(name)
    const raw = local.subarray(start, start + dir.readUInt32LE(20))
    const bytes = method === 8 ? inflateRawSync(raw) : raw
    if (bytes.length !== dir.readUInt32LE(24) || crc32(bytes) !== dir.readUInt32LE(16)) throw Error(name)
    if (!name.endsWith('/')) scan(path + '!' + name, bytes)
    record += 46 + dir.readUInt16LE(28) + dir.readUInt16LE(30) + dir.readUInt16LE(32)
  }
  if (!entries.has('main.lua') || record !== end || entries.size !== data.readUInt16LE(end + 10)) throw Error(path)
  report.archiveEntries = entries.size
}

function inspect(path) {
  const data = readFileSync(path)
  if (/\.(exe|dll)$/i.test(path)) inspectPE(path, data)
  if (path === (original ? game : 'dist/' + game)) inspectGame(path, data)
  else scan(path, data)
}
function walk(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = dir + '/' + entry.name
    if (entry.isDirectory()) walk(path)
    else inspect(path)
  }
}

if (original) {
  inspect(game)
  for (const file of readdirSync('.').filter(path => /\.dll$/i.test(path))) inspect(file)
} else {
  for (const file of readdirSync('.', { withFileTypes: true })) if (file.isFile()) inspect(file.name)
  for (const dir of ['editable', 'project', 'tools', 'runtime', 'dist']) walk(dir)
  if (!report.host || report.host !== report.images.find(img => img.path === 'runtime/love.exe')?.sha256)
    throw Error('Release host differs from runtime/love.exe')
}
const output = 'reports/audit-' + (original ? 'original' : 'standalone') + '.json'
mkdirSync('reports', { recursive: true })
writeFileSync(output, JSON.stringify(report, null, 2) + '\n')
console.log(output, report.files, 'files,', report.images.length, 'PE,', report.markers.length, 'marker files,', report.violations.length, 'alerts')
if (original) {
  if (!report.violations.some(item => item.path === game && /^steam_api\.dll$/i.test(item.dll)) ||
      !report.markers.some(item => item.path === game + '!game/steam.lua')) throw Error('Positive control failed')
} else if (report.violations.length) process.exitCode = 1

