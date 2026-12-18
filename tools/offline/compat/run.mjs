import {cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, renameSync, rmSync, writeFileSync} from "node:fs"
import {join, resolve} from "node:path"
import {spawnSync} from "node:child_process"
import {createHash} from "node:crypto"

const profile = resolve(process.argv[2] ?? join(process.env.APPDATA, "game_dev_studio"))
const saves = join(profile, "savegames")
const inputs = readdirSync(saves).filter(name => /\.gds$/i.test(name))
if (!inputs.length) throw Error("未找到旧存档")
mkdirSync("reports", {recursive:true})
const work = mkdtempSync(resolve("reports/compat-"))
const game = join(work, "game")
const runtime = join(work,"runtime")
const results = []
const hash = path => createHash("sha256").update(readFileSync(path)).digest("hex")
try {
  cpSync("project", game, {recursive:true})
  mkdirSync(runtime)
  for (const file of JSON.parse(readFileSync("tools/runtime.json","utf8")))
    cpSync(join("runtime",file),join(runtime,file))
  cpSync("runtime/mods/mod example", join(runtime,"mods/mod example"), {recursive:true})
  for (const file of ["main.lua","conf.lua"]) {
    renameSync(join(game,file),join(game,"original_"+file))
    cpSync(join("tools/compat",file),join(game,file))
  }
  for (const name of inputs) {
    const dir = mkdtempSync(join(work,"profile-"))
    const log = join(dir,"trace.txt")
    const source = join(saves,name)
    const files = new Map([[source,"input.gds"]])
    if (existsSync(source+"_preview")) files.set(source+"_preview","input.gds_preview")
    for (const cfg of ["user_settings.cfg","sound.cfg","gamedata.gdsd"]) {
      const file = join(profile,cfg)
      if (existsSync(file)) files.set(file,cfg)
    }
    for (const [file,target] of files) cpSync(file,join(dir,target))
    const result = spawnSync(join(runtime,"love.exe"),[game],{
      cwd:runtime, timeout:90000, encoding:"utf8",
      env:{...process.env, APPDATA:dir, LOCALAPPDATA:dir, GDS_TRACE:log, ALSOFT_DRIVERS:"null"}
    })
    const trace = existsSync(log) ? readFileSync(log,"utf8").trim().split(/\r?\n/) : []
    const unchanged = [...files].every(([file,target])=>hash(file)===hash(join(dir,target)))
    const row = {sha256:hash(source), status:result.status, error:result.error?.message, stderr:result.stderr, trace, unchanged}
    results.push(row)
    console.log(row)
    if (!unchanged || result.status!==0 || trace.at(-1)!=="complete") process.exitCode = 1
  }
  writeFileSync("reports/compat.json",JSON.stringify(results,null,2)+"\n")
} finally {
  rmSync(work,{recursive:true})
}
