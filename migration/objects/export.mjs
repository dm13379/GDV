import {cpSync, mkdirSync, mkdtempSync, readFileSync, renameSync, writeFileSync, rmSync} from "node:fs"
import {resolve, join} from "node:path"
import {spawnSync} from "node:child_process"

const root = resolve(import.meta.dirname, "../..")
const original = resolve(root, "standalone")
const temp = mkdtempSync(join(import.meta.dirname, "behavior-run-"))
try {
  cpSync(resolve(original, "project"), temp, {recursive:true})
  for (const name of ["main", "conf"]) renameSync(join(temp, name+".lua"), join(temp, "original_"+name+".lua"))
  cpSync(resolve(original, "tools/diff/conf.lua"), join(temp,"conf.lua"))
  const probe = readFileSync(resolve(original, "tools/diff/main.lua"), "utf8")
  const end = probe.indexOf("    assert(game.mainState)")
  if (end < 0) throw Error("未找到原游戏主菜单加载检查点")
  writeFileSync(join(temp,"main.lua"),probe.slice(0,end)+readFileSync(join(import.meta.dirname,"catalog.lua"), "utf8"))
  const log = join(temp,"log.txt")
  const p = spawnSync(resolve(original, "runtime/love.exe"), [temp], {
    cwd:temp, timeout:90000, encoding:"utf8",
    env:{...process.env, APPDATA:temp, LOCALAPPDATA:temp, GDS_TRACE:log, ALSOFT_DRIVERS:"null"}
  })
  if (p.error) throw p.error
  if (p.status !== 0) throw Error(readFileSync(log,"utf8")+p.stderr)
  const dest = resolve(root, "godot/sim/office")
  mkdirSync(dest,{recursive:true})
  cpSync(join(temp,"catalog.gd"),join(dest,"catalog.gd"))
} finally {
  rmSync(temp,{recursive:true})
}
