import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'

const output = new URL('../../godot/sim/market/platforms/player/', import.meta.url)
const parts = {}
for (const file of ['cpus', 'gpus', 'memory', 'storage', 'controllers']) {
  const path = new URL('../../standalone/editable/game/platform/parts/' + file + '.lua', import.meta.url)
  const blocks = readFileSync(path, 'utf8').split(/(?:local contr = |platformParts:registerNew\()\{/).slice(1)
  for (const block of blocks) {
    const [, id] = block.match(/id = "(\w+)"/)
    const [, type] = block.match(/partType = platformParts.TYPES\.(\w+)/)
    const part = {type}
    for (const key of ['devTime', 'devDifficulty', 'attractiveness', 'price', 'devCostMult', 'gameScale']) {
      const [, value] = block.match(new RegExp(key + ' = ([.0-9-]+),'))
      part[key] = Number(value)
    }
    part.progression = []
    part.genre = {}
    if (type === 'CONTROLLER') {
      const [, genres] = block.match(/genreMatch = \{([^}]+)\}/)
      for (const [, genre, value] of genres.matchAll(/(\w+) = ([.0-9]+)/g)) part.genre[genre] = Number(value)
    } else {
      for (const [, row] of block.matchAll(/\{([^{}]*scale = [^{}]+)\}/g)) {
        const {year, month, scale} = Object.fromEntries([...row.matchAll(/(\w+) = ([.0-9]+)/g)].map(([, k, v]) => [k, Number(v)]))
        if (!year || !month || !scale) throw Error(row)
        part.progression.push([year, month, scale])
      }
      if (!part.progression.length) throw Error(id)
    }
    parts[id] = part
  }
}
mkdirSync(output, {recursive:true})
writeFileSync(new URL('parts.gd', output), 'extends RefCounted\n\nconst DATA := ' + JSON.stringify(parts, null, '\t') + '\n')
