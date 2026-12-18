// 从仓库根执行 node migration/rivals/extract.mjs。仅转换注册表里的静态数据。
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'

const read = file => readFileSync(file, 'utf8').replaceAll('\r', '')
const project = 'standalone/project/game/'
const editable = 'standalone/editable/game/'
const source = editable + 'rival_game_companies/'
const registry = read(project + 'rival_game_companies/rival_game_companies.lua')
const constants = new Map()

function value(text) {
  if (constants.has(text)) return constants.get(text)
  const translation = text.match(/^_T\("[^"]+", (".*")\)$/)
  if (translation) return JSON.parse(translation[1])
  const arithmetic = text.match(/^(\S+) ([*/]) (\S+)$/)
  if (arithmetic) {
    const [, lhs, op, rhs] = arithmetic
    return op === '*' ? value(lhs) * value(rhs) : value(lhs) / value(rhs)
  }
  return JSON.parse(text)
}

for (const [, key, expression] of read(project + 'timeline.lua').matchAll(/^timeline\.((?:DAYS|WEEKS|MONTHS)_IN_\w+) = (.+)$/gm)) {
  constants.set('timeline.' + key, value(expression))
}
const prices = read(project + 'game/project.lua').match(/^gameProject\.PRICE_POINTS = \{([^}]+)\}/m)[1]
prices.split(',').forEach((amount, index) => constants.set('gameProject.PRICE_POINTS[' + (index + 1) + ']', value(amount)))
for (const [, key, expression] of registry.matchAll(/^rivalGameCompanies\.((?:DEFAULT_\w+|PRE_BANKRUPT_BUYOUT_PRICE_MULTIPLIER|SUSPICION_MAX)) = (.+)$/gm)) {
  constants.set('rivalGameCompanies.' + key, value(expression))
}

function table(body) {
  const lines = body.trim().split('\n').map(line => line.trim().replace(/,$/, '')).filter(Boolean)
  let index = 0
  function parse() {
    const keyed = /^\w+ = /.test(lines[index])
    const result = keyed ? {} : []
    while (lines[index] !== '}') {
      const line = lines[index++]
      const match = line.match(/^(\w+) = (.+)$/)
      if (Boolean(match) !== keyed) throw Error('不支持混合字段 ' + line)
      const expression = keyed ? match[2] : line
      const child = expression === '{' ? parse() : value(expression)
      if (keyed) result[match[1]] = child
      else result.push(child)
    }
    index++
    return result
  }
  const data = parse()
  if (index !== lines.length) throw Error('表尾存在未处理的字段')
  return data
}

const companies = {}
const slander = {}
for (const file of readdirSync(source).filter(name => name.endsWith('.lua')).sort()) {
  const lua = read(source + file)
  for (const [, method, body] of lua.matchAll(/^rivalGameCompanies\.register(New|Slander)\(\{\n([\s\S]*?)^\}\)/gm)) {
    // 网上造谣的两个回调是弹窗文本逻辑，不属于参数表。
    const data = table(body.split('\n\tgetBeginSlanderText = function')[0] + '\n}')
    const records = method === 'New' ? companies : slander
    if (!data.id || data.id in records) throw Error('缺少或重复 ID ' + file)
    if (method === 'New') {
      // math.huge 不能写入 JSON，缺失的威胁阈值由读取方按 INF 处理。
      for (const [, path, fallback] of registry.matchAll(/^\s*data\.([\w.]+) = data\.\1 or (rivalGameCompanies\.\w+)$/gm)) {
        const keys = path.split('.')
        const field = keys.pop()
        const owner = keys.reduce((obj, key) => obj[key], data)
        owner[field] ??= value(fallback)
      }
    }
    records[data.id] = data
  }
}
const maps = table(read(editable + 'gametypes/freeplay.lua').match(/^freeplay\.mapConfigs = \{([\s\S]*?^\})/m)[1])
for (const map of maps) {
  for (const id of map.rivals) if (!companies[id]) throw Error('未知公司 ' + id)
}
const names = table(read(project + 'rival_game_companies/rival_game_company.lua').match(/^rivalGameCompany\.PREMADE_NAMES = \{([\s\S]*?^\})/m)[1])
const output = 'godot/sim/market/rivals/catalog.json'
mkdirSync(dirname(output), { recursive: true })
writeFileSync(output, JSON.stringify({ companies, slander, maps, names }, null, 2) + '\n')
console.log({ companies: Object.keys(companies).length, slander: Object.keys(slander).length, maps: maps.length })
