import { readFileSync, readdirSync, mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { resolve } from 'node:path'
import luaparse from 'luaparse'

const root = fileURLToPath(new URL('../../', import.meta.url))
const source = resolve(root, 'standalone/editable/game')
const output = resolve(root, 'godot/sim/development/engines')

function value(node) {
  switch (node.type) {
    case 'BooleanLiteral':
    case 'NumericLiteral':
    case 'StringLiteral':
      return node.value
    case 'UnaryExpression':
      if (node.operator === '-') return -value(node.argument)
      break
    case 'BinaryExpression':
      if (node.operator === '*') return value(node.left) * value(node.right)
      break
    case 'MemberExpression':
      if (node.base.name === 'timeline' && node.identifier.name === 'DAYS_IN_YEAR') return 5 * 4 * 12
      break
    case 'CallExpression':
      if (node.base.name === '_T') return value(node.arguments[1])
      break
    case 'TableConstructorExpression':
      if (node.fields.every(field => field.type === 'TableValue')) {
        return node.fields.map(field => value(field.value))
      }
      return Object.fromEntries(node.fields
        .filter(field => field.value.type !== 'FunctionDeclaration')
        .map(field => {
          if (field.type !== 'TableKeyString') throw Error(JSON.stringify(field))
          return [field.key.name, value(field.value)]
        }))
  }
  throw Error(JSON.stringify(node))
}

const features = {}
const platforms = readdirSync(resolve(source, 'platform'))
  .filter(name => name.endsWith('.lua') && name !== 'polystation.lua')
  .map(name => 'platform/' + name)
for (const name of ['engine/engine_tasktypes.lua', 'platform/polystation.lua', ...platforms]) {
  const script = readFileSync(resolve(source, name), 'utf8').trimStart()
  const tree = luaparse.parse(script, { encodingMode: 'pseudo-latin1' })
  for (const statement of tree.body) {
    const call = statement.expression
    if (call?.base?.base?.name !== 'taskTypes' || call.base.identifier.name !== 'registerNew') continue
    const parent = call.arguments[2]?.value
    if (parent && !features[parent]) throw Error('Unresolved engine task ' + parent)
    const feature = { ...features[parent], ...value(call.arguments[0]) }
    if (feature.taskID !== 'engine_task' || !feature.id || features[feature.id]) throw Error(name + ': ' + feature.id)
    features[feature.id] = feature
  }
}
mkdirSync(output, { recursive: true })
writeFileSync(resolve(output, 'catalog.gd'),
  '# 由 migration/engine-catalog/extract.mjs 从原版引擎和平台任务表生成。\nextends RefCounted\n\nconst FEATURES: Dictionary = ' +
  JSON.stringify(features, null, '\t') + '\n')
console.log('Engine tasks:', Object.keys(features).length)

