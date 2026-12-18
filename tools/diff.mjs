import {cpSync, mkdirSync, mkdtempSync, readFileSync, renameSync, writeFileSync, rmSync, existsSync} from "node:fs"
import {resolve, join} from "node:path"
import {spawnSync} from "node:child_process"

mkdirSync("reports", {recursive: true})
const scratch = mkdtempSync(resolve("reports/behavior-run-"))

function run(name) {
  const dir = join(scratch, name)
  cpSync(name === "control" ? "project" : name, dir, {recursive:true})
  if (name === "control") {
    const file = join(dir, "game/timeline.lua")
    const source = readFileSync(file, "utf8")
    const edited = source.replace("timeline.baseYear = 1988", "timeline.baseYear = 1989")
    if (edited === source) throw Error("对照实验需要已恢复的 game/timeline.lua 和原始起始年")
    writeFileSync(file, edited)
  }
  for (const file of ["main.lua","conf.lua"]) {
    renameSync(join(dir,file), join(dir,"original_"+file))
    cpSync(join("tools/diff",file), join(dir,file))
  }
  cpSync("tools/diff/save.lua",join(dir,"save_probe.lua"))
  const log = join(dir,"trace.txt")
  writeFileSync(join(dir,"steam_appid.txt"),"773580")
  const p = spawnSync(resolve("runtime/love.exe"), [dir], {
    cwd:dir, timeout:90000, encoding:"utf8",
    env:{...process.env, APPDATA:dir, LOCALAPPDATA:dir, GDS_MOD:resolve("mods/mod example/files"), GDS_TRACE:log, ALSOFT_DRIVERS:"null"}
  })
  const trace = existsSync(log) ? readFileSync(log,"utf8").trim().split(/\r?\n/) : []
  const result = {name,status:p.status,trace,error:p.error?.message,stderr:p.stderr?.replace(/Steam_SetMinidumpSteamID:.*/g,"")}
  writeFileSync("reports/behavior-"+name+".json", JSON.stringify(result,null,2)+"\n")
  console.log(name, p.status, trace.slice(-5), p.error?.message ?? "")
  if (p.status !== 0 || trace.at(-1)!=="complete") process.exitCode = 1
  return trace
}

function compare(original, candidate, control) {
  for (let i=0;i<Math.max(original.length,candidate.length);i++) {
    if (original[i]===candidate[i]) continue
    console.log("首个差异",i+1,original[i],candidate[i])
    if (control && original[i]==="time|239|4|4|12|1988" && candidate[i]==="time|239|4|4|12|1989") return
    process.exitCode = 1
    return
  }
  if (control) throw Error("未检测到临时副本起始年变化")
  if (!process.exitCode) console.log("观察序列一致",original.length)
}

try {
  const original = run("baseline")
  compare(original,run("project"),false)
  if (process.argv.includes("--control")) compare(original,run("control"),true)
} finally {
  rmSync(scratch,{recursive:true})
}
