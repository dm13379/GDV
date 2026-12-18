import { cpSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from "node:fs"
import { join, resolve } from "node:path"
import { spawnSync } from "node:child_process"

// Follow migration/baseline/capture.mjs isolation, ending the shared probe just after naming.
const source = resolve(import.meta.dirname, "../../standalone")
const probes = join(source, "tools/diff")
const main = readFileSync(join(probes, "main.lua"), "utf8")
const marker = '    if timeline:getSpeed() ~= 1 then timeline:setSpeed(1) end'
if (main.split(marker).length !== 2) throw Error("找不到唯一的工作室命名检查点")
const experiment = main.slice(0, main.indexOf(marker)) + `
    assert(game.curGametype.id == "freeplay" and studio:getName() == "Prowfish")
    assert(frameController:getFrameCount() == 0)
    for _, balance in ipairs({0, 1, -1, 0, 0, 0, 0}) do
        studio:setFunds(balance)
        studio:handleBankruptcy()
        local top = frameController.allFrames[frameController:getFrameCount()]
        record("bankruptcy",studio:getFunds(),studio.bankruptcyMonths,
            top ~= nil and top:getTitle() == _T("GAME_OVER_TITLE", "Game Over"))
    end
    game.quit()
    record("complete")
end
`
const scratch = mkdtempSync(join(import.meta.dirname, "behavior-run-"))
const project = join(scratch, "project")
const log = join(scratch, "trace.txt")
try {
  cpSync(join(source, "project"), project, { recursive: true })
  for (const name of ["main.lua", "conf.lua"]) renameSync(join(project, name), join(project, "original_" + name))
  cpSync(join(probes, "conf.lua"), join(project, "conf.lua"))
  writeFileSync(join(project, "main.lua"), experiment)
  const result = spawnSync(join(source, "runtime/love.exe"), [project], {
    cwd: project, timeout: 90000, encoding: "utf8",
    env: { ...process.env, APPDATA: project, LOCALAPPDATA: project, ALSOFT_DRIVERS: "null",
      GDS_MOD: join(probes, "example"), GDS_PHASE: "project", GDS_TRACE: log }
  })
  if (result.error) throw result.error
  const lines = readFileSync(log, "utf8").trimEnd().split(/\r?\n/)
  if (result.status !== 0 || lines.at(-1) !== "complete") throw Error([result.status, result.stderr, ...lines.slice(-15)].join("\n"))
  const rows = lines.filter(line => line.startsWith("bankruptcy|")).map(line => {
    const [topic, funds, months, over] = line.split("|")
    return [topic, Number(funds), Number(months), JSON.parse(over)]
  })
  console.log(rows)
  writeFileSync(join(import.meta.dirname, "trace.json"), "[\n  " + rows.map(row => JSON.stringify(row)).join(",\n  ") + "\n]\n")
} finally {
  rmSync(scratch, { recursive: true })
}
