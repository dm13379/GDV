import { readFileSync, writeFileSync } from 'node:fs'

const root = new URL('../../', import.meta.url)
const read = path => readFileSync(new URL(path, root), 'utf8').replaceAll('\r', '')
const source = name => read('standalone/editable/game/platform/' + name + '.lua')
const registration = read('standalone/project/game/platform/platforms.lua')
const calendar = read('standalone/project/game/timeline.lua')
const parameter = key => Number(calendar.match(new RegExp('^timeline\\.' + key + ' = (\\d+)$', 'm'))[1])
const days = parameter('MONTHS_IN_YEAR') * parameter('WEEKS_IN_MONTH') * parameter('DAYS_IN_WEEK')
const defaults = {
  frustrationMultiplier: 1, defaultAttractiveness: 0, licenseCost: 0, quad: 'platform_pc_1',
  cutPerSale: 0, developmentTimeAffector: 0.5, postExpireOnMarketTime: days, startingFakeGames: 10
}

// Only parse literal registration tables. The PC scale and sprite functions are native game rules.
function literal(text, locals = {}) {
  const tokens = text.replace(/^\t(?:getMaxProjectScale|getDisplayQuad) = function\b[^]*?^\tend,\n/gm, '')
    .match(/"(?:[^"\\]|\\.)*"|[\w.]+|-\d+(?:\.\d+)?|\S/g)
  let i = 0
  function take(expected) {
    const actual = tokens[i++]
    if (expected !== undefined && expected !== actual) throw Error(`Expected ${expected}, got ${actual} at token ${i}`)
    return actual
  }
  function value() {
    const token = take()
    if (token === '{') {
      const result = tokens[i+1] === '=' ? {} : []
      while (tokens[i] !== '}') {
        if (Array.isArray(result)) result.push(value())
        else {
          const key = take()
          take('=')
          if (tokens[i] === '_T') {
            take('_T')
            take('(')
            result[key + 'Key'] = value()
            take(',')
            result[key] = value()
            take(')')
          } else result[key] = value()
        }
        if (tokens[i] !== '}') take(',')
      }
      take('}')
      return result
    }
    if (token === 'timeline.DAYS_IN_YEAR') return days
    if (Object.hasOwn(locals, token)) return locals[token]
    return JSON.parse(token)
  }
  const data = value()
  if (i !== tokens.length) throw Error('Unexpected tokens after registration')
  return data
}

function records(text, registry) {
  const locals = {}
  for (const [, name, body] of text.matchAll(/^local (\w+) = (\{[^]*?^\})$/gm)) locals[name] = literal(body)
  const pattern = new RegExp('^' + registry + ':registerNew\\((\\{[^]*?^\\})(?:, "(\\w+)")?\\)$', 'gm')
  const rows = [...text.matchAll(pattern)].map(([, body, parent]) => [literal(body, locals), parent])
  if (rows.length !== text.split(registry + ':registerNew({').length - 1) throw Error('Incomplete ' + registry)
  return rows
}

const manufacturers = {}
for (const [data] of records(source('platform_manufacturers'), 'consoleManufacturers')) {
  if (manufacturers[data.id]) throw Error('Duplicate manufacturer ' + data.id)
  manufacturers[data.id] = {minimumRatingOffsetForBonus: 0, platforms: [], ...data}
}
const catalog = {}
for (const [, name] of registration.matchAll(/^require\("game\/platform\/(\w+)"\)/gm)) {
  if (name === 'platform') continue
  if (name === 'platform_parts') break
  for (const [data, parent] of records(source(name), 'platforms')) {
    if (catalog[data.id]) throw Error('Duplicate platform ' + data.id)
    if (parent && !catalog[parent]) throw Error('Unknown parent ' + parent)
    catalog[data.id] = {...catalog[parent], ...defaults, ...data}
    manufacturers[data.manufacturer].platforms.push(data.id)
  }
}
for (const [name, data] of Object.entries({catalog, manufacturers})) {
  const file = new URL('godot/sim/market/platforms/' + name + '.json', root)
  writeFileSync(file, JSON.stringify(data, null, 2) + '\n')
  console.log(name, Object.keys(data).length)
}
