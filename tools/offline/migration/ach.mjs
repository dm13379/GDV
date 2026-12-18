import {readFileSync, readdirSync, unlinkSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'

export function migrate(root) {
  const game = join(root, 'game')
  unlinkSync(join(game, 'achievements.lua'))

  function edit(path, ...changes) {
    const file = join(game, path)
    const original = readFileSync(file, 'utf8')
    let text = original.replaceAll('\r\n', '\n')
    for (const [pattern, replacement = ''] of changes) {
      const next = text.replace(pattern, replacement)
      if (next === text) throw new Error(`${path}: missing ${pattern}`)
      text = next
    }
    writeFileSync(file, original.includes('\r\n') ? text.replaceAll('\n', '\r\n') : text)
  }

  // Keep old save records opaque. No new game should inherit another save's progress.
  edit('game.lua',
    [/^\tlocal data = game\.GAME_TYPES_BY_ID\[campaignID\]\n\n\tif data\.achievementOnFinish then[\s\S]*?ENUM\.SCENARIO_NORMAL_DIFFICULTY\)\n\tend\n\n/m],
    ['data.achievements = achievements:save()', 'data.achievements = game.legacyAchievements'],
    ['achievements:remove()', 'game.legacyAchievements = nil'],
    [/achievements:init\(\)/g, 'game.legacyAchievements = nil'],
    ['if decoded.achievements then\n\t\t\tachievements:load(decoded.achievements)\n\t\tend',
      'game.legacyAchievements = decoded.achievements'])

  for (const name of readdirSync(join(game, 'gametypes'))) {
    if (!name.endsWith('.lua')) continue
    const path = join('gametypes', name)
    const pattern = /^\w+\.achievementOnFinish = [^\n]*\n|^function \w+:preventAchievements\(\)\n\treturn (?:false|true)\nend\n\n/gm
    if (pattern.test(readFileSync(join(game, path), 'utf8').replaceAll('\r\n', '\n'))) edit(path, [pattern])
  }

  const award = [/^\t+achievements:attemptSetAchievement\(achievements\.ENUM\.\w+\)\n/gm]
  for (const file of ['game/project.lua', 'platform/player_platform.lua', 'rival_game_companies/rival_game_company.lua']) {
    edit(file, award)
  }
  edit('engine/engine.lua',
    [/\n\n\t\tlocal valid = true\n\n\t\tfor key, data in ipairs\(engineStats\.registered\) do[\s\S]*?ENUM\.ENGINE_STATS_MAXED\)\n\t\tend/])
  edit('review/review.lua',
    [/\n\n\t\tif gameObj:getOwner\(\):isPlayer\(\) then\n\t\t\tachievements:attemptSetAchievement\(achievements\.ENUM\.NEW_STANDARD\)\n\t\tend/])
  edit('contract_work/contractor.lua',
    ['\n\n\t\tif deadlinePenalty <= 0 then\n\t\t\tcontractWork:advanceContractAchievements()\n\t\tend'])
  edit('contract_work/contract_work.lua',
    [/^contractWork\.CONTRACT_ACHIEVEMENTS = \{[^}]*\}\n/m],
    [/^function contractWork:advanceContractAchievements\(\)\n[\s\S]*?^end\n\n/m])
  edit('studio/studio.lua',
    [/^studio\.employeeCountAchievements = \{[^}]*?[\s\S]*?^function studio:verifyEmployeeCountAchievements\(devCount\)\n[\s\S]*?^end\n\n/m],
    [/^studio\.fundAchievements = \{[\s\S]*?^function studio:verifyFundAchievements\(\)\n[\s\S]*?^end\n\n/m],
    [/^\tself\.(?:employee|fund)AchvID = 1\n/gm],
    [/^\tself:verify(?:EmployeeCount|Fund)Achievements\([^\n]*\)\n/gm],
    [/^studio\.ACHIEVEMENT_RESET_EXCLUSION_REASONS = \{[^}]*\}\n\n/m],
    [/^studio\.MIN_EMPLOYEES_FOR_ACHIEVEMENT = 20\n/m],
    [/^\tif not studio\.ACHIEVEMENT_RESET_EXCLUSION_REASONS\[leaveReason\] then\n\t\tachievements:setProgress\([^\n]+\n\tend\n\n/m],
    [/^\t\tif #self\.hiredDevelopers >= studio\.MIN_EMPLOYEES_FOR_ACHIEVEMENT then\n\t\t\tachievements:changeProgress\([^\n]+\n\t\tend\n\n/m],
    [/^\t\tif payoutTarget:isPlayer\(\) and payout > 0 then\n\t\t\tachievements:attemptSetAchievement\(achievements\.ENUM\.WIN_COURT\)\n\t\tend\n\n/m],
    award)
}
