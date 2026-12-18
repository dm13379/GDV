import {readFileSync, writeFileSync} from "node:fs"
const source = readFileSync(new URL("../../standalone/editable/game/activities/basic_activities.lua",import.meta.url), "utf8")
const rows = source.split("activities:registerNew({").slice(1).map(block=>{
  const number = (key, fallback) => {
    const value = block.match(new RegExp("\\b"+key+" = ([0-9.]+)"))
    if(value) return Number(value[1])
    if(fallback === undefined) throw Error(key)
    return fallback
  }
  const section = key => block.match(new RegExp(key+" = \\{([\\s\\S]*?)\\n\\t\\}"))?.[1] ?? ""
  const id = block.match(/\bid = "(\w+)"/)[1]
  const [,label,name] = block.match(/\bdisplay = _T\("(\w+)", "([^"]+)"\)/)
  const [low,high] = section("randomEnjoymentOffset").split(",").map(Number)
  const interests = Object.fromEntries([...section("contributingInterests").matchAll(/(\w+) = ([0-9.]+)/g)].map(([,k,v])=>[k, Number(v)]))
  const knowledge = Object.fromEntries([...section("knowledgeIncrease").matchAll(/id = "(\w+)",\s*min = (\d+),\s*max = (\d+)/g)].map(([,k,a,b])=>[k,[Number(a),Number(b)]]))
  const refusal = [...section("chanceToTurnDown").matchAll(/(\w+) = \{\s*(add|mul) = ([\d.]+)/g)].map(([,k,op,v])=>[k,op,Number(v)])
  const row = {label,name,price:number("costPerEmployee"),rating:number("baseEnjoymentRating"),minimum:number("minimumPeopleAmount",0),
    penalty:number("notEnoughPeopleEnjoymentReduction",0),repeat_days:number("reducedEnjoymentTime"),reduction:number("maxReducedEnjoyment"),
    self_pay:number("notOnTheHouseEnjoymentScale"),teamwork:number("enjoymentToTeamworkExperience",0),
    new_interest:block.match(/mainInterest = "(\w+)"/)?.[1] ?? "",low,high,interests,knowledge,refusal}
  return '\t"'+id+'": '+JSON.stringify(row)
})
writeFileSync(new URL("../../godot/sim/staff/activities/catalog.gd", import.meta.url), "extends RefCounted\n\nconst DATA := {\n"+rows.join(",\n")+"\n}\n")
