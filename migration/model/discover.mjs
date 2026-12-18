import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { join } from 'node:path'

const root = fileURLToPath(new URL('../../standalone/', import.meta.url))
const filter = new RegExp(process.argv[2] ?? '', 'i')
const project = join(root, 'project')
const paths = readdirSync(project, { recursive: true })
  .map(path => path.replaceAll('\\', '/'))
  .filter(path => /^(game\/.*|main|load_game)\.lua$/.test(path)).sort()
const patterns = {
  module: /^\s*require\(["']([^"']+)/,
  definition: /^\s*(?:local\s+)?function\s+([\w:.]+)\s*\(/,
  registration: /^\s*([\w.]+[.:]register\w*)\s*\(/,
  emission: /\bevents:fire\(([^,)]+)/,
  reference: /\b([\w.]+\.EVENTS\.\w+)/,
  random: /\b((?:love\.)?math\.random\w*)\(/,
  save: /\b((?:saved|data)\.\w+)\s*=\s*[^\n]*[.:]save\w*\(/,
  input: /\b([\w.]+[.:](?:handle|on)(?:Key|Mouse|Click|Text)\w*)\(/,
  audio: /\b([\w.]+[.:]play\w*[Ss]ound\w*)\(/,
}
for (const path of paths) {
  const file = (existsSync(join(root, 'editable', path)) ? 'editable/' : 'project/') + path
  const source = readFileSync(join(root, file), 'utf8')
  if (source.startsWith('\x1bLJ')) throw new Error('缺少可读源码 ' + file)
  for (const [i, line] of source.split(/\r?\n/).entries()) {
    if (/^\s*--/.test(line)) continue
    for (const [kind, pattern] of Object.entries(patterns)) {
      const match = pattern.exec(line)
      if (!match) continue
      const record = [kind, match[1], file + ':' + (i + 1), line.trim()].join('\t')
      if (filter.test(record)) console.log(record)
    }
  }
}
