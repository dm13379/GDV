import {cpSync, mkdirSync, mkdtempSync, readFileSync, renameSync, writeFileSync, rmSync, existsSync} from "node:fs"
import {resolve, join} from "node:path"
import {spawnSync} from "node:child_process"

const probes = import.meta.dirname
const lines = file => readFileSync(file, "utf8").trimEnd().split(/\r?\n/)
const history = process.argv.indexOf("--history-mods")
const prefix = history === -1 ? "" : "history-"
const baseline = lines(join(probes, prefix+"baseline.txt"))
mkdirSync("reports", {recursive: true})
const scratch = mkdtempSync(resolve("reports/behavior-run-"))

function prepare(name) {
  const dir = join(scratch, name)
  cpSync("project", dir, {recursive:true})
  if (history !== -1) cpSync(resolve(process.argv[history+1]), join(dir, "mods"), {recursive:true})
  if (name === "control") {
    const file = join(dir, "game/timeline.lua")
    const source = readFileSync(file, "utf8")
    const edited = source.replace("timeline.baseYear = 1988", "timeline.baseYear = 1989")
    if (edited === source) throw Error("对照实验需要原始起始年源码")
    writeFileSync(file, edited)
  }
  for (const file of ["main.lua","conf.lua"]) {
    renameSync(join(dir,file), join(dir,"original_"+file))
    cpSync(join(probes,file), join(dir,file))
  }
  for (const file of ["save","reload"]) cpSync(join(probes,file+".lua"), join(dir,file+"_probe.lua"))
  return dir
}

function run(name, dir, expected) {
  const log = join(scratch, name+".txt")
  const p = spawnSync(resolve("runtime/love.exe"), [dir], {
    cwd:dir, timeout:90000, encoding:"utf8",
    env:{...process.env, APPDATA:dir, LOCALAPPDATA:dir, GDS_MOD:join(probes,"example"),
      GDS_TRACE:log, GDS_PHASE:name, ALSOFT_DRIVERS:"null"}
  })
  const trace = existsSync(log) ? lines(log) : []
  const result = {name,status:p.status,trace,expected,error:p.error?.message,stderr:p.stderr,stdout:p.stdout}
  if (name !== "restart") {
    const historical = lines(join(probes,"history-"+(name === "project" ? "baseline" : name)+".txt"))
    result.historicalDifferences = historical.flatMap((original,i) => original === trace[i] ? [] : [{index:i+1,original,actual:trace[i]}])
  }
  writeFileSync("reports/behavior-"+prefix+name+".json", JSON.stringify(result,null,2)+"\n")
  if (p.error) throw p.error
  if (p.status !== 0 || trace.at(-1)!=="complete") throw Error(name+" 运行失败 "+p.status+"\n"+trace.slice(-10).join("\n")+"\n"+p.stderr)
  const difference = baseline.findIndex((line,i) => line !== trace[i])
  if (name === "control") {
    if (baseline[difference] !== "time|239|4|4|12|1988" || trace[difference] !== "time|239|4|4|12|1989")
      throw Error("负对照未检出预期的起始年变化")
    console.log("首次检出变化", difference+1, baseline[difference], trace[difference])
  }
  for (let i=0;i<Math.max(expected.length,trace.length);i++) {
    if (expected[i] !== trace[i]) throw Error([name,"差异",i+1,expected[i],"→",trace[i]].join(" "))
  }
  console.log(name, "观察序列一致", trace.length)
}

try {
  const dir = prepare("project")
  run("project", dir, baseline)
  run("restart", dir, baseline.filter(line => /^(config|window|main|load|frame|reload|reload-ledger|menu|complete)(\||$)/.test(line)))
  if (process.argv.includes("--control")) run("control", prepare("control"), lines(join(probes,prefix+"control.txt")))
} finally {
  rmSync(scratch,{recursive:true})
}

