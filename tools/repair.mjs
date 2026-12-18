import { decode } from './asm.mjs'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'

const files = JSON.parse(readFileSync('recovered/report.json')).files
for (const { path, reason } of files) {
  if (reason !== 'operands') continue
  const source = 'recovered/' + path
  const base = decode(readFileSync('baseline/' + path)).prototypes
  const candidate = decode(readFileSync(source + '.debug')).prototypes
  const lines = readFileSync(source, 'utf8').split(/\r?\n/)
  const edits = []
  for (const [i, proto] of candidate.entries()) {
    for (const [pc, [op, , index]] of proto.instructions.entries()) {
      if (op === 'JMP' && base[i].instructions[pc][1] === proto.instructions[pc][1] + 1) {
        const n = proto.debug.lines[pc] - 1
        lines[n] = lines[n].replace(/\(not ([\w.]+) or not ([\w.]+)\) and true/, 'not ($1 and $2 or false)')
          .replace(/not ([\w.]+) or ([\w.]+) ~= ([\w.:]+(?:\(\))?)/, 'not ($1 and $2 == $3)')
      }
      if (op !== 'TDUP' && op !== 'TNEW') continue
      const expected = base[i].instructions[pc][2]
      if (expected === index) continue
      let start = proto.debug.lines[pc] - 1
      if (!lines[start].endsWith('{') || (proto.debug.lines[pc - 1] === start + 1 &&
          ['TDUP', 'TNEW'].includes(proto.instructions[pc - 1][0]))) start++
      if (!lines[start]?.endsWith('{')) continue
      const indent = lines[start].match(/^\t*/)[0]
      const fields = []
      let end = start + 1
      for (; end < lines.length && !lines[end].startsWith(indent + '}'); end++) {
        const text = lines[end].slice(indent.length + 1)
        if (!text || text.startsWith('\t') || text.startsWith('}')) continue
        fields.push(end)
      }
      if (end === lines.length) continue
      if (op === 'TNEW' && expected >> 11) {
        // 显式数字键和隐式列表索引会产生不同的预分配提示。
        fields.filter(line => !lines[line].trimStart().startsWith('[')).forEach((line, n) => {
          lines[line] = lines[line].replace(/^(\t+)/, '$1[' + (n + 1) + '] = ')
        })
      }
      if (op !== 'TDUP') continue
      const { hash, array } = proto.kgc.at(-index - 1)
      if (array.length || !hash.length || fields.length <= hash.length) continue
      const literal = line => hash.some(([key]) => lines[line].trimStart().startsWith(key + ' = '))
      if (index > expected) {
        const tail = fields.slice(-hash.length)
        if (tail.every(literal)) edits.push([start + 1, tail[0], end])
        continue
      }
      if (!fields.slice(0, hash.length).every(literal)) continue
      // 反编译器将静态键提前，导致模板在动态值所需常量之前进入常量池。
      edits.push([start + 1, fields[hash.length], end])
    }
  }
  for (const [first, split, end] of edits.sort(([a], [b]) => b - a)) {
    const literals = lines.slice(first, split)
    literals[literals.length - 1] = literals.at(-1).replace(/,$/, '')
    lines[end - 1] += ','
    lines.splice(first, end - first, ...lines.slice(split, end), ...literals)
  }
  const target = 'vendor/repaired/' + path
  mkdirSync(dirname(target), { recursive: true })
  // 连续三个退出分支被反编译器合并成单个条件，原有反向跳转丢失。
  const text = lines.join('\n').replace(
    /^(\t*)repeat\n([^\n]+)\n\n\1\tif (.+?) == 0 or (.+?) or (.+?) then\n\1\t\tbreak\n\1\tend\n\n\1\tif false then\n\1\t\tbreak\n\1\tend\n\1until false$/gm,
    (_, indent, body, index, valid, stop) => [
      indent + 'while true do', body, '',
      indent + '\tif ' + index + ' ~= 0 then',
      indent + '\t\tif not ' + valid + ' then',
      indent + '\t\t\tif ' + stop + ' then',
      indent + '\t\t\t\tbreak',
      indent + '\t\t\tend',
      indent + '\t\telse',
      indent + '\t\t\tbreak',
      indent + '\t\tend',
      indent + '\telse',
      indent + '\t\tbreak',
      indent + '\tend',
      indent + 'end'
    ].join('\n'))
  writeFileSync(target, text)
}
