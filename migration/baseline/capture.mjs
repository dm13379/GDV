import { cpSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs"
import { join, resolve } from "node:path"
import { spawnSync } from "node:child_process"

if (process.argv.length !== 3) throw Error("用法 node migration/baseline/capture.mjs 输出目录")
const output = resolve(process.argv[2])
const root = resolve(import.meta.dirname, "../..")
const source = join(root, "standalone")
const probes = join(source, "tools/diff")
const read = file => readFileSync(file, "utf8")
const baseline = read(join(probes, "baseline.txt")).trimEnd().split(/\r?\n/)
const restart = baseline.filter(line => /^(config|window|main|load|frame|reload|reload-ledger|menu|complete)(\||$)/.test(line))
const main = read(join(probes, "main.lua"))
const anchor = "assert(timeline:getMonth()==3)"
if (main.split(anchor).length !== 2) throw Error("找不到唯一的第三月检查点")
const extension = read(join(import.meta.dirname, "extend.lua"))
const scratch = mkdtempSync(join(root, "behavior-run-"))
const project = join(scratch, "project")

function parse(value) {
  if (value === "true" || value === "false") return value === "true"
  return value.trim() && Number.isFinite(Number(value)) ? Number(value) : value
}

function run(phase) {
  const log = join(scratch, phase + ".txt")
  const result = spawnSync(join(source, "runtime/love.exe"), [project], {
    cwd: project, timeout: 90000, encoding: "utf8",
    env: { ...process.env, APPDATA: project, LOCALAPPDATA: project, ALSOFT_DRIVERS: "null",
      GDS_MOD: join(probes, "example"), GDS_PHASE: phase, GDS_TRACE: log }
  })
  if (result.error) throw result.error
  const lines = read(log).trimEnd().split(/\r?\n/)
  if (result.status !== 0) throw Error([phase, result.status, result.stderr, ...lines.slice(-15)].join("\n"))
  const expected = phase === "restart" ? restart : baseline
  const observed = phase === "restart" ? lines : [...lines.slice(0, baseline.length - 2), ...lines.slice(-2)]
  for (let i = 0; i < Math.max(expected.length, observed.length); i++) {
    if (expected[i] !== observed[i]) throw Error(`${phase} 第 ${i+1} 行差异 ${expected[i]} → ${observed[i]}`)
  }
  return lines.map(line => line.split("|").map(parse))
}

try {
  cpSync(join(source, "project"), project, { recursive: true })
  for (const name of ["main.lua", "conf.lua"]) renameSync(join(project, name), join(project, "original_" + name))
  writeFileSync(join(project, "main.lua"), main.replace(anchor, () => anchor + "\ndo\n" + extension + "\nend\n"))
  cpSync(join(probes, "conf.lua"), join(project, "conf.lua"))
  for (const name of ["save", "reload"]) cpSync(join(probes, name + ".lua"), join(project, name + "_probe.lua"))
  const traces = { trace: run("project"), restart: run("restart") }
  mkdirSync(output, { recursive: true })
  for (const [name, rows] of Object.entries(traces)) {
    writeFileSync(join(output, name + ".json"), "[\n  " + rows.map(row => JSON.stringify(row)).join(",\n  ") + "\n]\n")
  }
} finally {
  rmSync(scratch, { recursive: true })
}
