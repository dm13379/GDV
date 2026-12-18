import {existsSync, readFileSync, writeFileSync} from "node:fs"
const modes = {}
for (const name of ["standard", "tutorial_construction","tutorial_employees","tutorial_projects","story_mode","scenario_back_in_the_game","scenario_pay_denbts","scenario_ravioli_and_pepperoni","scenario_console_domination","scenario_developer_commentary","freeplay"]) {
  const path = "/game/gametypes/"+name+".lua"
  const src = readFileSync((existsSync("standalone/editable"+path) ? "standalone/editable":"standalone/project")+path,"utf8").replaceAll("\r","")
  const base = src.match(/game.registerGameType\(\w+, "(\w+)"/)?.[1]
  const mode = {...modes[base]}
  const refs = {"timeline.baseYear":1988,"timeline.DAYS_IN_MONTH":20,"timeline.DAYS_IN_YEAR":240}
  for (const [,key,value] of src.matchAll(/^(?:local |\w+\.)(\w+) = (\{\n[^]*?^\}|[^\n]+)/gm)) {
    if (!"id display description objectiveList startMoney startTime orderWeight playerCharacterStartAge playerCharacterFinishAge playerCharacterLearnSpeedMultiplier startingSkillLevel startingGenres startingThemes map rivals rivalBuildings targetRival startingEmployees objects allowPlatformAdvertisement allowTrends unlockTechAtStartTime startingGeneratedEngines extraEnginesPerYear maxEngines startingEngineName startingUserCount startingReputation restrictActions startingHUDVisibility hireTime mapConfigs startingYears startFundMultipliers usersPerYear moneyToPayOff fundsToFinish timeLimit employeeCount targetReputation yearLimit campaignFinishedText name".split(" ").includes(key)) continue
    const tokens = value.match(/"(?:\\.|[^"\\])*"|[\w.]+|[{}=,()*+]/g)
    function take(t) { if (tokens.shift() !== t) throw Error(name+" "+key+" expected "+t) }
    function parse() {
      const t = tokens.shift()
      if (t==="{") {
        const dict = tokens[1]==="=" || tokens[0]==="}" && key==="rivalBuildings"
        const out = dict ? {} : []
        while (tokens[0]!=="}") {
          if (dict) {const k=tokens.shift();take("=");out[k]=parse()}
          else out.push(parse())
          if(tokens[0]===",") tokens.shift()
        }
        take("}")
        return out
      }
      if(t==="_format"){take("(");const s=parse();take(",");const k=parse();take(",");tokens.shift();take(")");return s.replace(k,mode.name)}
      if(t==="_T"){take("(");parse();take(",");const s=parse();take(")");return s}
      if(t.startsWith("walls."))return t.slice(6)
      if(t.endsWith(".targetRival"))return mode.targetRival
      if(t in refs)return refs[t]
      return JSON.parse(t)
    }
    let item=parse()
    if(tokens[0]==="*"){tokens.shift();item*=parse()}
    if(tokens[0]==="+"){tokens.shift();item+=parse()}
    if(tokens.length) throw Error(name+" "+key+" "+tokens)
    if(key==="hireTime")refs[key]=item
    else mode[key]=item
  }
  const comma = n=>n?.toLocaleString("en-US")
  const replacements = {YEARS:mode.yearLimit/240 || mode.playerCharacterFinishAge-mode.playerCharacterStartAge, MONEY:comma(mode.fundsToFinish||mode.startMoney), LEARN_SPEED:mode.playerCharacterLearnSpeedMultiplier, EMPLOYEES:mode.employeeCount, REP:comma(mode.targetReputation), RIVALS:mode.rivals.length, DEBT:comma(mode.moneyToPayOff), TIME:mode.timeLimit/240+" years"}
  mode.description=mode.description.replace(/\b[A-Z_]+\b/g,s=>replacements[s]??s)
  modes[name]=mode
}
delete modes.standard
const data = JSON.stringify(modes, (key, value) =>
  key === "startFundMultipliers" ? value.map(n => JSON.rawJSON(Number.isInteger(n) ? n.toFixed(1) : String(n))) : value, "\t")
writeFileSync("godot/sim/campaign/modes.gd","extends RefCounted\n\nconst DATA := "+data+"\n")

