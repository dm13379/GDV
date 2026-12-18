import { createHash } from 'node:crypto'
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { crc32, deflateRawSync, inflateRawSync } from 'node:zlib'

process.chdir(fileURLToPath(new URL('../', import.meta.url)))
const game = 'game_dev_studio.exe'
const hash = data => createHash('sha256').update(data).digest('hex')

function files(dir, includeDirectories = false) {
  return readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile() || (includeDirectories && entry.isDirectory()))
    .map(entry => relative(dir, resolve(entry.parentPath, entry.name)).replaceAll('\\', '/') +
      (entry.isDirectory() ? '/' : ''))
    .sort()
}

function extract() {
  const image = readFileSync(game)
  const end = image.length - 22
  const central = end - image.readUInt32LE(end + 12)
  const prefix = central - image.readUInt32LE(end + 16)
  if (image.readUInt32LE(end) !== 0x06054b50 || prefix !== 50176)
    throw Error('未知发行文件布局')
  mkdirSync('runtime', { recursive: true })
  const host = image.subarray(0, prefix)
  writeFileSync('runtime/love.exe', host)
  const release = [{ path: game, bytes: image.length, sha256: hash(image) }]
  for (const path of readdirSync('.').filter(p => /\.(dll|ico)$/i.test(p))
    .concat('license.txt', 'readme.txt', 'mods', 'mods_staging')) {
    cpSync(path, 'runtime/' + path, { recursive: true })
  }
  for (const path of files('runtime')) {
    if (path === 'love.exe') continue
    const data = readFileSync(path)
    release.push({ path, bytes: data.length, sha256: hash(data) })
  }
  const entries = []
  let offset = prefix
  let index = central
  while (offset < central) {
    const local = image.subarray(offset)
    const record = image.subarray(index)
    if (local.readUInt32LE() !== 0x04034b50 || record.readUInt32LE() !== 0x02014b50 ||
        record.readUInt32LE(42) !== offset - prefix || local.readUInt16LE(6) !== 0)
      throw Error('ZIP 目录不匹配 ' + offset)
    const nameEnd = 30 + local.readUInt16LE(26)
    const path = local.toString('utf8', 30, nameEnd)
    const start = nameEnd + local.readUInt16LE(28)
    const size = local.readUInt32LE(18)
    const method = local.readUInt16LE(8)
    if (!path || path.startsWith('/') || path.includes('\\') || path.includes(':') ||
        path.split('/').includes('..') || ![0, 8].includes(method) ||
        path !== record.toString('utf8', 46, 46 + record.readUInt16LE(28))) throw Error(path)
    const raw = local.subarray(start, start + size)
    const data = method === 8 ? inflateRawSync(raw) : raw
    if (data.length !== local.readUInt32LE(22) || crc32(data) !== local.readUInt32LE(14) ||
        crc32(data) !== record.readUInt32LE(16)) throw Error('ZIP 内容损坏 ' + path)
    for (const root of ['baseline/', 'project/']) {
      const target = root + path
      if (path.endsWith('/')) mkdirSync(target, { recursive: true })
      else if (root === 'baseline/' || !existsSync(target)) {
        mkdirSync(dirname(target), { recursive: true })
        writeFileSync(target, data)
      }
    }
    entries.push({ path, offset, method, compressed: size, bytes: data.length, sha256: hash(data) })
    offset += start + size
    index += 46 + record.readUInt16LE(28) + record.readUInt16LE(30) + record.readUInt16LE(32)
  }
  if (offset !== central || index !== end || entries.length !== image.readUInt16LE(end + 10))
    throw Error('ZIP 目录不完整')
  writeFileSync('baseline.json', JSON.stringify({ release, host: { bytes: prefix, sha256: hash(host) }, entries }, null, 2) + '\n')
  console.log('已提取 ZIP 条目', entries.length)
}

function build(input = 'project', output = 'dist') {
  if (!existsSync(input + '/main.lua') || !existsSync(input + '/conf.lua'))
    throw Error('工程缺少 main.lua 或 conf.lua')
  if (resolve(output) === process.cwd() || resolve(input) === resolve(output))
    throw Error('输出目录不可覆盖发行文件或工程')
  const host = readFileSync('runtime/love.exe')
  const chunks = [host]
  const directory = []
  const manifest = []
  let offset = 0
  for (const path of files(input, true)) {
    const name = Buffer.from(path)
    const folder = path.endsWith('/')
    const data = folder ? Buffer.alloc(0) : readFileSync(input + '/' + path)
    const compressed = folder ? data : deflateRawSync(data)
    const local = Buffer.alloc(30)
    local.writeUInt32LE(0x04034b50)
    local.writeUInt16LE(20, 4)
    local.writeUInt16LE(0x800, 6)
    local.writeUInt16LE(folder ? 0 : 8, 8)
    local.writeUInt16LE(33, 12) // 1980-01-01
    local.writeUInt32LE(crc32(data), 14)
    local.writeUInt32LE(compressed.length, 18)
    local.writeUInt32LE(data.length, 22)
    local.writeUInt16LE(name.length, 26)
    chunks.push(local, name, compressed)
    const central = Buffer.alloc(46)
    central.writeUInt32LE(0x02014b50)
    central.writeUInt16LE(20, 4)
    local.copy(central, 6, 4)
    if (folder) central.writeUInt32LE(16, 38)
    central.writeUInt32LE(offset, 42)
    directory.push(central, name)
    manifest.push({ path, offset: offset + host.length, bytes: data.length, sha256: hash(data) })
    offset += local.length + name.length + compressed.length
  }
  const records = Buffer.concat(directory)
  const end = Buffer.alloc(22)
  end.writeUInt32LE(0x06054b50)
  end.writeUInt16LE(manifest.length, 8)
  end.writeUInt16LE(manifest.length, 10)
  end.writeUInt32LE(records.length, 12)
  end.writeUInt32LE(offset, 16)
  const image = Buffer.concat([...chunks, records, end])
  cpSync('runtime', output, { recursive: true, filter: path =>
    !['runtime/love.exe', 'runtime/developer.exe'].includes(path.replaceAll('\\', '/')) })
  writeFileSync(output + '/' + game, image)
  writeFileSync(output + '/build.json', JSON.stringify({ sha256: hash(image), entries: manifest }, null, 2) + '\n')
  console.log('已构建', game, hash(image))
}

switch (process.argv[2]) {
  case 'extract': extract(); break
  case 'build': build(process.argv[3], process.argv[4]); break
  default: throw Error('node tools/pack.mjs extract | build [project] [dist]')
}
