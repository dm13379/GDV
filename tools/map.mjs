import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { decode } from './asm.mjs'

// IMAGE_IMPORT_DESCRIPTOR names live at RVAs, which need section-relative offsets on disk.
function imports(bytes) {
  const pe = bytes.readUInt32LE(60)
  const optional = pe + 24
  const machine = bytes.readUInt16LE(pe + 4)
  const arch = {332:'x86', 34404:'x64'}[machine]
  if (!arch) throw Error('Unknown PE machine ' + machine)
  const table = optional + bytes.readUInt16LE(pe + 20)
  function offset(rva) {
    for (let i = 0; i < bytes.readUInt16LE(pe + 6); i++) {
      const section = table + 40 * i
      const delta = rva - bytes.readUInt32LE(section + 12)
      if (delta >= 0 && delta < bytes.readUInt32LE(section + 16))
        return delta + bytes.readUInt32LE(section + 20)
    }
    throw Error('Unknown import RVA ' + rva)
  }
  const dlls = []
  const directory = bytes.readUInt32LE(optional + (arch === 'x64' ? 120 : 104))
  if (directory)
    for (let p = offset(directory); bytes.readUInt32LE(p + 12); p += 20) {
      const start = offset(bytes.readUInt32LE(p + 12))
      dlls.push(bytes.toString('ascii', start, bytes.indexOf(0, start)))
    }
  return {arch, imports:dlls}
}

const native = JSON.parse(execFileSync('powershell.exe', ['-NoProfile', '-Command',
  'Get-ChildItem game_dev_studio.exe,*.dll | ForEach-Object { @{file=$_.Name; version=$_.VersionInfo.FileVersion} } | ConvertTo-Json']))
for (const item of native) {
  const bytes = readFileSync(item.file)
  Object.assign(item, imports(bytes))
  if (item.file === 'lua51.dll') item.banner = bytes.toString('latin1').match(/LuaJIT [0-9.]+/)[0]
}

const files = new Set(readdirSync('baseline', {recursive:true}).map(path => path.replaceAll('\\', '/')))
const modules = {}
for (const path of [...files].sort()) {
  if (!path.endsWith('.lua')) continue
  const {prototypes} = decode(readFileSync('baseline/' + path))
  const loads = []
  const globals = new Set()
  for (const [index, {kgc, instructions}] of prototypes.entries()) {
    for (const [i, [op, base, key]] of instructions.entries()) {
      if (op !== 'GGET') continue
      const name = kgc.at(-1 - key)
      globals.add(name)
      if (name !== 'require' && name !== 'dofile' && name !== 'loadfile') continue
      const site = {prototype:index, pc:i+1, loader:name}
      const [arg, reg, k] = instructions[i+1] ?? []
      const [call, fn, count, c] = instructions[i+2] ?? []
      if (arg === 'KSTR' && reg === base + 1 && fn === base &&
          ((call === 'CALL' && c === 2) || (call === 'CALLT' && count === 2))) {
        site.literal = kgc.at(-1-k)
        const target = name === 'require' ? site.literal.replaceAll('.', '/') + '.lua' : site.literal
        site.file = files.has(target) ? target : null
      }
      loads.push(site)
    }
  }
  modules[path] = {topLevel:prototypes.length-1, loads, globals:[...globals].sort()}
}
writeFileSync('docs/modules.json', JSON.stringify({native, modules}, null, 2) + '\n')
