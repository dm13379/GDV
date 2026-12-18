import { readFileSync, writeFileSync } from 'node:fs'

const sources = [
  'developer/roles_manager_dialogues.lua',
  'developer/roles_software_engineer_dialogues.lua',
  'logic_pieces/mmo_subscriptions_logic_piece.lua'
]
const dialogue = new Map()
const managerTopics = /MMO|FEEDBACK_ANALYSIS|^MANAGER_SUBS_LOSS|^MANAGER_GAME_PRICING_FINISHED_/
for (const source of sources) {
  const script = readFileSync(new URL('../../standalone/editable/game/' + source, import.meta.url), 'utf8')
  for (const match of script.matchAll(/\b_T\(\s*"([^"]+)"\s*,\s*("(?:[^"\\]|\\.)*")\s*\)/g)) {
    const [, key, quoted] = match
    if (source === sources[0] && !managerTopics.test(key)) continue
    const text = JSON.parse(quoted)
    if (dialogue.has(key) && dialogue.get(key) !== text) throw new Error('Conflicting dialogue key ' + key)
    dialogue.set(key, text)
  }
}
const entries = Array.from(dialogue, ([key, text]) => '\t' + JSON.stringify(key) + ': ' + JSON.stringify(text))
writeFileSync(new URL('../../godot/sim/market/mmo_dialogue.gd', import.meta.url),
  'extends RefCounted\n\n# 由 migration/market/mmo_dialogue.mjs 从单机版提取。\nconst TEXT := {\n' + entries.join(',\n') + '\n}\n')
console.log(dialogue.size)
