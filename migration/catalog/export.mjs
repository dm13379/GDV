import {cpSync, mkdtempSync, readFileSync, renameSync, writeFileSync, rmSync, mkdirSync} from "node:fs"
import {resolve, join} from "node:path"
import {spawnSync} from "node:child_process"

const root = resolve(import.meta.dirname, "../..")
const original = resolve(root, "standalone")
const probe = join(original, "tools/diff")
const out = resolve(root, "godot/sim/development/catalog")
mkdirSync(out, {recursive:true})
const scratch = mkdtempSync(join(root, "behavior-run-catalog"))
try {
  cpSync(join(original,"project"), scratch, {recursive:true})
  for (const file of ["main.lua","conf.lua"]) renameSync(join(scratch,file),join(scratch,"original_"+file))
  cpSync(join(probe,"conf.lua"),join(scratch,"conf.lua"))
  const setup = readFileSync(join(probe,"main.lua"),"utf8").split("    assert(game.mainState)")[0]
  writeFileSync(join(scratch,"main.lua"),setup+readFileSync(join(import.meta.dirname,"export.lua"),"utf8"))
  const log = join(scratch,"trace.txt")
  const run = spawnSync(join(original,"runtime/love.exe"),[scratch],{cwd:scratch,windowsHide:true,encoding:"utf8",timeout:90000,
    env:{...process.env,APPDATA:scratch,LOCALAPPDATA:scratch,GDS_TRACE:log,GDS_MOD:join(probe,"example"),ALSOFT_DRIVERS:"null"}})
  if (run.error) throw run.error
  if (run.status !== 0) throw Error(readFileSync(log,"utf8")+run.stderr)
  const data = JSON.parse(readFileSync(join(scratch,"data.json"),"utf8"))
  const output = ["# Generated from the running game by migration/catalog/export.mjs.", "extends RefCounted", ""]
  for (const [name, values] of Object.entries(data)) {
    console.log(name,Object.keys(values).length)
    if (Array.isArray(values)) { output.push("const "+name+" := "+JSON.stringify(values), ""); continue }
    output.push("const "+name+" := {")
    for (const [key, value] of Object.entries(values)) output.push("\t"+(name==="STANDARDS" ? key : JSON.stringify(key))+": "+JSON.stringify(value)+",")
    output.push("}", "")
  }
  writeFileSync(join(out,"registered.gd"),output.join("\n"))
} finally {
  rmSync(scratch,{recursive:true})
}


