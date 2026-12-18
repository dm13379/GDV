import { inflateSync } from 'node:zlib'
import { execFileSync } from 'node:child_process'
import { readFileSync, readdirSync, mkdirSync, writeFileSync } from 'node:fs'

function readMap(file) {
  const b = inflateSync(readFileSync(file))
  const seen = []
  let i = 0
  function read() {
    const tag = b[i++]
    if (tag < 128) return tag - 27
    if (tag < 192) return seen[tag - 128]
    if (tag < 224 || tag === 244) {
      const n = tag === 244 ? read() : tag - 192
      const value = b.toString('utf8', i, i + n)
      i += n
      seen.push(value)
      return value
    }
    if (tag === 240) {
      const n = read()
      let value = n ? [] : {}
      seen.push(value)
      for (let j = 0; j < n; j++) value.push(read())
      const keys = read()
      if (n && keys) {
        const index = seen.indexOf(value)
        seen[index] = value = Object.fromEntries(value.map((item, k) => [k + 1, item]))
      }
      for (let j = 0; j < keys; j++) value[read()] = read()
      return value
    }
    if (tag === 243) return seen[read()]
    if (tag === 245) return b.readInt32LE((i += 4) - 4)
    if (tag === 246) return b.readDoubleLE((i += 8) - 8)
    if (tag === 247) return null
    if (tag === 248 || tag === 249) return tag === 249
    if (tag === 250) return b.readInt16LE((i += 2) - 2)
    throw Error('Unexpected map field type ' + tag)
  }
  const map = read()
  if (i !== b.length) throw Error('Trailing map data')
  return map
}

// The building sources contain only nested literal tables and direction keys.
const directions = { UP: 1, RIGHT: 2, DOWN: 4, LEFT: 8 }
const buildings = new Map()
const source = 'standalone/editable/game/buildings'
for (const file of readdirSync(source)) {
  const text = readFileSync(source + '/' + file, 'utf8')
  for (const match of text.matchAll(/officeBuildingInserter:registerNew\(([^)]+)\)/g)) {
    const json = match[1].replaceAll('math.huge', '"INF"')
      .replace(/\[walls\.(\w+)\] =/g, (_, key) => '"' + directions[key] + '":')
      .replace(/(\w+) =/g, '"$1":')
      .replace(/\{(\s*)(?=[{\d])|[{}]/g, (() => {
        const stack = []
        return (token, space) => {
          if (token === '}') return stack.pop()
          stack.push(space === undefined ? '}' : ']')
          return space === undefined ? '{' : '['
        }
      })())
    const b = JSON.parse(json)
    if (buildings.has(b.id)) throw Error('Duplicate prefab ' + b.id)
    buildings.set(b.id, b)
  }
}

const roofCycles = [[23,24,25,26],[27,28,29,30],[31,32,33,34],[35,351,36,361],[37,371,372,373]]
function place(p) {
  const b = buildings.get(p.id)
  const {cost, floors = 3, floorCost = 20000, expandable = {}} = b
  const w = Math.max(...b.tiles.map(t => t.x))
  const h = Math.max(...b.tiles.map(t => t.y))
  const rotation = p.rotation ?? 1
  const turn = Math.log2(rotation)
  function position({x,y}, unit = 1) {
    const [dx,dy] = [[x,y],[h*unit-y,x],[w*unit-x,h*unit-y],[y,w*unit-x]][turn]
    return {x:p.x*unit+dx, y:p.y*unit+dy}
  }
  const tiles = b.tiles.map(t => {
    const walls = [0,0,0,0]
    t.walls?.forEach((value,i) => {walls[(i+turn)%4] = value})
    const cycle = roofCycles.find(ids => ids.includes(t.roof))
    const roof = cycle ? cycle[(cycle.indexOf(t.roof)+turn)%4] : t.roof ?? 0
    return {...position(t), id:t.id ?? 0, walls, roof}
  })
  function object(o, unit) {
    const {x,y} = position(o,unit)
    return {class:o.class, x,y, rotation:2**((Math.log2(o.rotation ?? 1)+turn)%4)}
  }
  const objects = [...(b.objects ?? []), b.mainDoor].map(o => {
    const item = object(o,1)
    if (o === b.mainDoor) item.main = true
    // officeBuildingInserter:createObject offsets using unrotated tile dimensions.
    const square = ['workplace','barbell_bench','squat_rack'].includes(o.class)
    if ((turn === 1 || turn === 2) && (square || ['bookshelf','snack_vending_machine'].includes(o.class))) item.x--
    if ((turn === 2 || turn === 3) && square) item.y--
    return item
  })
  const roofObjects = (b.roofObjects ?? []).map(o => object(o,48))
  return {playerOwned:false, ...p, rotation, cost, floors, floorCost, expandable, tiles, objects, roofObjects}
}

const dest = 'godot/sim/office/maps'
mkdirSync(dest, {recursive:true})
const buildingsByIndex = []
const maps = readdirSync('standalone/project/maps').map(filename => {
  const map = readMap('standalone/project/maps/'+filename)
  map.prefabs = map.prefabs.map(place)
  for (const prefab of map.prefabs) {
    const byIndex = new Map(prefab.tiles.map(tile => [tile.y * (map.width + 1) + tile.x, tile]))
    buildingsByIndex.push({prefab, byIndex})
  }
  return {filename, map}
})

// setTileIndexes iterates a table keyed by grid index. Its order breaks placement ties.
const input = buildingsByIndex.map(({byIndex}) => [...byIndex.keys()].join(',')).join('\n')
const orders = execFileSync(process.env.SystemRoot + '/SysWOW64/WindowsPowerShell/v1.0/powershell.exe',
  ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', 'migration/maps/order.ps1'],
  {input, encoding:'utf8'}).trim().split(/\r?\n/)
if (orders.length !== buildingsByIndex.length) throw Error('Missing building tile order')
for (const [i, {prefab, byIndex}] of buildingsByIndex.entries()) {
  const keys = orders[i].split(',').map(Number)
  if (keys.length !== byIndex.size || keys.some(k => !byIndex.has(k))) throw Error(prefab.id)
  prefab.tiles = keys.map(k => byIndex.get(k))
}
for (const {filename,map} of maps) {
  const literal = JSON.stringify(map).replaceAll('"INF"','INF')
    .replace(/"expandable":\{[^}]*\}/g, s => s.replace(/"(\d+)":/g,'$1:'))
    .replaceAll('},{','},\n{')
  writeFileSync(dest + '/' + filename.replace('.gdsmap','.gd'), 'extends RefCounted\n\nconst DATA: Dictionary = '+literal+'\n')
  console.log(filename, map.prefabs.length, map.prefabs.filter(p=>p.playerOwned).map(p=>[p.id,p.tiles.length,p.objects.length]))
}

