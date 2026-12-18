import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
const root = new URL('../../', import.meta.url)
const read = path => readFileSync(new URL('standalone/'+path,root),'utf8').replaceAll('\r','')
const modes = {}, definitions = {}
const constants = {'timeline.DAYS_IN_MONTH':20, 'timeline.DAYS_IN_YEAR':240}
function value(s) {
  if (s in constants) return constants[s]
  if (/^\d+$/.test(s)) return Number(s)
  if (s === 'true' || s === 'false') return s === 'true'
  if (s.startsWith('"')) return JSON.parse(s)
  if (s.includes(' * ')) return s.split(' * ').reduce((n,k)=>n*value(k),1)
  if (s.startsWith('gameTypeData.')) throw Error(s)
  return s
}
for(const file of readdirSync(new URL('standalone/project/game/gametypes',root))){
  const src=read('project/game/gametypes/'+file)
  const list=src.match(/^\w+\.objectiveList = \{([^}]+)\}/m)
  if(!list) continue
  modes[src.match(/^\w+\.id = "([^"]+)"/m)[1]]=JSON.parse('['+list[1]+']')
  for(const [,key,expr] of src.matchAll(/^\w+\.(yearLimit|fundsToFinish|timeLimit|moneyToPayOff|targetReputation|employeeCount) = (.*)$/gm))
    constants['gameTypeData.'+key]=value(expr)
}
function parse(lines,indent) {
  const keys={}, list=[]
  while(lines.length) {
    const line=lines.shift()
    if(line.startsWith(indent.slice(1)+'}')) break
    if(!line.startsWith(indent)||line[indent.length]==='\t') continue
    const [,key,expr]=line.trim().replace(/,$/,'').match(/^(?:(?:\[?([\w.]+)\]?) = )?(.*)$/)
    if(!expr) continue
    let item
    if(expr==='{') item=parse(lines,indent+'\t')
    else if(expr.startsWith('function(')){
      const body=[]
      while(lines.length && !lines[0].startsWith(indent+'end'))body.push(lines.shift())
      lines.shift()
      const fn=body.join('\n')
      if(key==='elementID') keys.elementID=fn.includes('getDevPlayerPlatforms')?'active_platform':'active_game'
      if(key==='getClickIDs') keys.clickIDs=['active_platform']
      if(key==='onAttach'&&fn.includes('setAutoClose(false)')) keys.keepOpen=true
      if(key==='checkMethod') keys.event=fn.match(/event == (\S+)/)[1]
      if(key==='verificationCallback') keys.condition=fn.includes('newSpeed')?'speed':fn.includes('DEVELOPMENT_TYPE.MMO')?'mmo':fn.includes('on_my_own')?'advertise':'player'
      if(key==='onFinish'&&fn.includes('setHUDVisibility'))keys.hud=Number(fn.match(/setHUDVisibility\((\d+)\)/)[1])
      continue
    } else if(key==='description'||key==='name') item=expr.match(/_T\("[^"]+", "((?:[^"\\]|\\.)*)"/)?.[1]??expr
    else item=value(expr)
    if(key)keys[key]=item
    else list.push(item)
  }
  return list.length?list:keys
}
for(const file of readdirSync(new URL('standalone/editable/game/objectives',root),{recursive:true}).filter(f=>f.endsWith('.lua')).sort()){
  const src=read('editable/game/objectives/'+file)
  for(const block of src.split('objectiveHandler:registerNewObjective({').slice(1)){
    const obj=parse(block.split('\n'),'\t')
    const parent=block.match(/^}, "([^"]+)"\)/m)?.[1]
    if(parent) {
      definitions[obj.id]={...definitions[parent],...obj}
      continue
    }
    const task=obj.task
    const tracks=(task.sequences??[task]).map(track=>track.tasks)
    definitions[obj.id]={...obj,tracks,required:task.mainSequences??[1]}
  }
}
for(const obj of Object.values(definitions)){
  delete obj.task
  for(const track of obj.tracks) for(const step of track) if(!step.id)throw Error(JSON.stringify(step))
}
writeFileSync(new URL('godot/sim/campaign/objectives/catalog.gd',root),'extends RefCounted\n\nconst MODES = '+JSON.stringify(modes,null,'\t')+'\nconst DEFINITIONS = '+JSON.stringify(definitions,null,'\t')+'\n')
