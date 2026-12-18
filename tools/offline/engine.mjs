import { createHash } from 'node:crypto'
import { existsSync, globSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { basename, join } from 'node:path'

const target = 'standalone/runtime'
const crt = process.env.GDS_CRT || Array.from(globSync(
  'Microsoft Visual Studio/*/*/VC/Redist/MSVC/14.52.37025/x86/Microsoft.VC145.CRT',
  { cwd: process.env.ProgramFiles, withFileTypes: true }
)).map(d => join(d.parentPath, d.name)).sort().at(-1)
if (!crt) throw new Error('Set GDS_CRT to the Visual Studio x86 Redistributable CRT directory')
const inputs = {
  'tools/offline/engine/love.exe': 'a5a697862ebb6687135d9caa465f3e245b29728e01654c6b69edb83447dfd6cd',
  'tools/offline/engine/SDL2.dll': '9167e1156ee574e1b822c31f043d5f3874c733b70780b06bd215f62bfeb3ee8e',
  'love.dll': '0dba2d953aaad96f9669bf54d1896b7f60b719f2b7abf70102f57f5110c3ecd9',
  'lua51.dll': '07167f512b67081b93c2536f1d0aaa41d6d723cc4905f7218c48e231790d2dbe',
  'mpg123.dll': '8b5c693cd38449b3f2ccdbe1d1ddadc93869910723e69aabcf31b2c3a2b713bc',
  'OpenAL32.dll': 'e1e66e4aa24b3ef8069b9469763ef750ab2b3f96d478a9bfb6b6b9873601be34',
  'msvcr120.dll': '86e39b5995af0e042fcdaa85fe2aefd7c9ddc7ad65e6327bd5e7058bc3ab615f',
  'msvcp140.dll': '916eaa54e02ab03f8065a487aed6c7960fcd70556aad0b27de547fff9d603d47',
  'license.txt': 'a139c8385c0f4a1df1769d8f1b8329b0d83ec91ce2722b568489fbf25fecc64b',
  [join(crt,'vcruntime140.dll')]: 'd097ea772560718f27c24d3e5788072b6abf8a8dadc3cee4335d7a7e52d9601d'
}
const output = new Map()
for (const [file, hash] of Object.entries(inputs)) {
  const data = file === 'license.txt'
    ? Buffer.from(readFileSync(file, 'utf8').replace(/\r?\n/g, '\r\n'))
    : readFileSync(file)
  if (createHash('sha256').update(data).digest('hex') !== hash)
    throw new Error('Unexpected SHA-256 for ' + file)
  output.set(basename(file), data)
}
if (existsSync(target)) {
  for (const file of readdirSync(target))
    if (!output.has(file)) throw new Error('Unexpected runtime entry: ' + file)
}
mkdirSync(target, { recursive: true })
for (const [file, data] of output) writeFileSync(join(target,file), data)
