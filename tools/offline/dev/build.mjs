import { createHash } from 'node:crypto'
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { crc32, deflateRawSync } from 'node:zlib'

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
  mkdirSync(output + '/mods', { recursive: true })
  for (const file of JSON.parse(readFileSync('tools/runtime.json', 'utf8')))
    if (file !== 'love.exe') cpSync('runtime/' + file, output + '/' + file)
  writeFileSync(output + '/' + game, image)
  const sha256 = hash(image)
  if (resolve(output) === resolve('dist')) {
    mkdirSync('reports', { recursive: true })
    writeFileSync('reports/build.json', JSON.stringify({ sha256, entries: manifest }, null, 2) + '\n')
  }
  console.log('已构建', resolve(output, game), sha256)
}

if (!process.argv[2] || resolve(process.argv[2]) === resolve('project')) await import('./compile.mjs')
build(process.argv[2], process.argv[3])
