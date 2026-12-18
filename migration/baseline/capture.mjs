import { cpSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs"
import { join, resolve } from "node:path"
import { spawnSync } from "node:child_process"

const screens = process.argv[3] === "--screens"
const continuous = process.argv[3] === "--continuous"
const projects = continuous || process.argv[3] === "--projects"
if (process.argv.length !== (screens || projects ? 4 : 3)) throw Error("用法 node migration/baseline/capture.mjs 输出目录 [--screens | --projects | --continuous]")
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
const platformProbe = read(join(import.meta.dirname, "platform.lua"))
const trendProbe = read(join(import.meta.dirname, "trends.lua"))
const inputProbe = read(join(import.meta.dirname, "platform-input.lua"))
const bribeProbe = read(join(import.meta.dirname, "bribes.lua"))
const projectProbe = projects ? read(join(import.meta.dirname, "rival-projects.lua")) : ""
const conf = read(join(probes, "conf.lua")).replace("record(\"config\",", `
local historicalRecord = record
function record(...)
    historicalRecord(...)
    local file = assert(io.open(os.getenv("GDS_TRACE") .. ".precise", "a"))
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if i > 1 then assert(file:write("|")) end
        assert(file:write(type(value) == "number" and string.format("%.17g", value) or tostring(value)))
    end
    assert(file:write("\\n"))
    assert(file:close())
end
record("config",`)
function screenProbe() {
  const capture = `
local function capture(name, redraw)
    if redraw then
        love.graphics.clear()
        love.draw()
    end
    local png = love.graphics.newScreenshot(true):encode("png")
    local file = assert(io.open(os.getenv("GDS_SCREEN_DIR") .. "/" .. name .. ".png", "wb"))
    assert(file:write(png:getString()))
    assert(file:close())
end
`
  return capture + main
    .replace("love.graphics.present()", 'if i == 360 then capture("menu") end\n            love.graphics.present()')
    .replace('record("naming",', 'love.update(1/60)\n    capture("naming", true)\n    record("naming",')
    .replace(/record\("studio",[^\r\n]+/, '$&\n    capture("office", true)\n    game.quit()\n    do return end')
}
const scratch = mkdtempSync(join(root, "behavior-run-"))
const project = join(scratch, "project")
const platformLog = join(scratch, "platform.txt")

function parse(value) {
  if (value === "true" || value === "false") return value === "true"
  return value.trim() && Number.isFinite(Number(value)) ? Number(value) : value
}

function run(phase) {
  const log = join(scratch, phase + ".txt")
  const profile = phase === "screens" ? join(scratch, "screen-profile") : project
  mkdirSync(profile, { recursive: true })
  const result = spawnSync(join(source, "runtime/love.exe"), [project], {
    cwd: project, timeout: 90000, encoding: "utf8",
    env: { ...process.env, APPDATA: profile, LOCALAPPDATA: profile, ALSOFT_DRIVERS: "null",
      GDS_MOD: join(probes, "example"), GDS_PHASE: phase, GDS_TRACE: log, GDS_SCREEN_DIR: scratch,
      GDS_PLATFORM: platformLog }
  })
  if (result.error) throw result.error
  const lines = read(log).trimEnd().split(/\r?\n/)
  if (result.status !== 0) throw Error([phase, result.status, result.stderr, ...lines.slice(-15)].join("\n"))
  const expected = phase === "restart" ? restart : phase === "screens" ?
    baseline.slice(0, baseline.findIndex(line => line.startsWith("studio|")) + 1) : baseline
  // Only the prefix up to the save point has an identical action sequence in the continuous run.
  const sharedEnd = baseline.findIndex(line => line.startsWith("preview|"))
  const continuousContract = rows => [...rows.slice(0, sharedEnd),
    ...rows.slice(sharedEnd).filter(line => /^(loan|month|end|menu|complete)(\||$)/.test(line))]
  const reference = continuous ? continuousContract(expected) : expected
  const observed = continuous ? continuousContract(lines) :
    phase === "project" ? [...lines.slice(0, expected.length - 2), ...lines.slice(-2)] : lines
  for (let i = 0; i < Math.max(reference.length, observed.length); i++) {
    if (reference[i] !== observed[i]) throw Error(`${phase} 第 ${i+1} 行差异 ${reference[i]} → ${observed[i]}`)
  }
  return read(log + ".precise").trimEnd().split(/\r?\n/).map(line => line.split("|").map(parse))
}

try {
  cpSync(join(source, "project"), project, { recursive: true })
  for (const name of ["main.lua", "conf.lua"]) renameSync(join(project, name), join(project, "original_" + name))
  writeFileSync(join(project, "main.lua"), main
    .replace('love.filesystem.load("save_probe.lua")()', save => projects
      ? 'observeRivalBoosts("before")\n    ' + (continuous ? 'love.update(1/60)' : save) + '\n    observeRivalBoosts("after")' : save)
    .replace("mode:begin()", () => [inputProbe, bribeProbe, projectProbe].filter(Boolean)
      .map(probe => 'do\n' + probe + '\nend\n').join("") + '    mode:begin()')
    .replace('record("world",', () => 'do\n' + platformProbe + '\nend\ndo\n' + trendProbe + '\nend\n    record("world",')
    .replace(anchor, () => anchor + "\ndo\n" + extension + "\nend\n"))
  writeFileSync(join(project, "conf.lua"), conf)
  for (const name of ["save", "reload"]) cpSync(join(probes, name + ".lua"), join(project, name + "_probe.lua"))
  const traces = { trace: run("project") }
  if (!continuous) traces.restart = run("restart")
  const rowsFrom = suffix => read(platformLog + suffix).trimEnd().split(/\r?\n/).map(line => line.split("|").map(parse))
  traces.platform = rowsFrom("")
  traces.trends = read(join(scratch, "project.txt.trends")).trimEnd().split(/\r?\n/).map(line => line.split("|").map(Number))
  if (projects) {
    const records = rowsFrom(".projects")
    traces["rival-projects"] = records
    traces[continuous ? "team-continuous" : "team-reload"] = records.filter(([kind, day, , phase, , , task]) =>
      kind === "load_team" || (kind === "boost" && phase !== "daily") ||
      ([1, 5, 50, 100, 150, 240].includes(Math.floor(day)) &&
        (kind === "boost" || kind === "daily" || (kind === "active" && task !== "nil"))))
  }
  traces["platform-input"] = rowsFrom(".input").map(([time, rating, theme, genre, ...ids]) => [time, rating, theme, genre, ids])
  traces["platform-daily"] = rowsFrom(".daily")
  traces.bribes = rowsFrom(".bribes").map(([day, company_id, reviewer_id, index, draw, project, player_known, already_revealed, before, after, revealed]) =>
    ({ day, company_id, reviewer_id, reviewer_index: index === "" ? null : index, roll: draw === "" ? null : draw,
      project, player_known, already_revealed, before, after, revealed }))
  mkdirSync(output, { recursive: true })
  for (const [name, rows] of Object.entries(traces)) {
    writeFileSync(join(output, name + ".json"), "[\n  " + rows.map(row => JSON.stringify(row)).join(",\n  ") + "\n]\n")
  }
  if (screens) {
    writeFileSync(join(project, "main.lua"), screenProbe())
    run("screens")
    for (const name of ["menu.png", "naming.png", "office.png"]) cpSync(join(scratch, name), join(output, name))
  }
} finally {
  rmSync(scratch, { recursive: true })
}
