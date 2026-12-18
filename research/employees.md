# 原版员工与招聘链路

依据当前工作区 `game_dev_studio.exe` 内的 LuaJIT 模块。行号是调试段中的函数起始行。以下是静态调查，实机对照需单独记录。在仓库根目录运行以下命令可打印一段原始指令与常量，替换路径和行号可定位其他函数。只读解码器取自 `mcl/prowfish:tools/asm.mjs` 的 `decode`。

```powershell
node --input-type=module -e "import {decode} from './research/asm.mjs';import {execFileSync} from 'node:child_process';let p=decode(execFileSync('tar',['-xOf','game_dev_studio.exe','game/employee_circulation.lua'])).prototypes.find(p=>p.debug.firstLine===461);console.log(p.debug.locals,p.instructions,p.kgc.reverse(),p.numbers)"
```

## 生成和保存

- `game/game.lua:2754,2776` 的 `game.generateRandomEmployee()` 和 `game.generateSpecificEmployee(name,surname,level,role,age,isFemale,skipFactValidation,addInterests,nationality)` 都用点调用。原版先创建员工、分配身份和能力，再设置特质、兴趣与知识。主角也经过后者，随后才打上主角标记（2644）。公司文化不应从角色生成参数反推。
- `game/employee_circulation.lua:419,784,908` 的配置员工、广告应聘者和普通求职者都调用指定生成函数。旧档、离职重返市场的员工可绕过生成入口。建议首次需要时生成个人偏好、权重与底线，放进独立命名的 `developer:setFact`，以 `getFact` 读取，避免每次查看或发邀请时重新抽取。
- `game/developer/developer.lua:3628–3640,5343,5415` 的员工保存和加载包含 `facts`。`employee_circulation.lua:1215,1264` 分别处理求职者、离职缓冲池、广告候选人和待处理候选人。独立保存员工资料能跨公司转签，连续冲突天数则属于本次任职，应随离职或冲突解除清零。

## 玩家招聘

| 路径 | 原版行为与接入建议 |
|---|---|
| 公开求职 | `employee_circulation.lua:461,522` 每天对已发邀请的员工判定 `math.randomf(1,100) < getAcceptChance(employee)`。原值优先取 `acceptChanceOverride`、必接事实，其次取保底与按声望、技能、资金计算值的较大者，上限可超过 100。保留任务强制结果和原版掷骰。一般邀请可先限制到百分比范围再根据文化调整，触碰底线返回 0。原版负责弹窗、移出列表、录用与清除邀请。 |
| 收购转签 | `game/rival_game_companies/rival_game_company.lua:1735` 用同一接受率决定哪些员工与玩家签约。仅检查 `hasOfferedWork()` 会漏掉收购。 |
| 广告招募 | `employee_circulation.lua:390,396` 的 `acceptListingCandidate(searchData,candidate)` 与 `acceptCandidate(candidate)` 分别从广告列表及到期待处理列表移除人选，直接调用 `finishHiringEmployee` 并发送录用事件。两处须在录用前判断。拒绝时按 404 的流程移出对应列表、调用员工的 `remove()`，发出 `CANDIDATE_REFUSED` 并说明原因。到期列表没有 `searchData`。全部录用按钮（`game/gui/employee_circulation/accept_all_candidates_button.lua:13`）倒序调用这两个入口。 |
| 挖人 | `rival_game_company.lua:2974` 的 `finishPlayerStealAttempt(index,employeeObject,extraMoney)` 用员工的 `getStealAttemptChance(extraMoney)` 乘公司系数决定成败，然后清理事实和队列。仅对玩家发起的挖人调整接受率，保留原版成功、失败和清理流程。 |

不要统一拦截 `studio:hireEmployee`。到这一步，部分路径已通知成功，开局配置员工也会经过此处。

## 在职与离职

`developer.lua:3706,4069` 的 `getNewDayDriveChange()` 返回非负恢复值。`handleNewDay()` 另算长期未休假损耗、更新动力，并处理离职考虑、度假和挫败感。文化冲突可减少玩家公司在职非主角的每日动力恢复。低动力会影响开发效率和度假请求，无法保证持续冲突最终离职。

持续触碰底线需独立累计天数，提前显示冲突维度与离职风险。不要改写 `timeToConsiderLeaving`，拒绝加薪和声望下降已使用该计时（1395、1694）。`announceLeavingStudio`（3569）触发可用加薪挽留的通用对话。不可妥协的底线宜用独立原因反馈，并沿用 `finishLeaveOption`（3614）的 `studio:fireEmployee(employee, studio.EMPLOYEE_LEAVE_REASONS.LEFT)`。原版 `game/studio/studio.lua:2964` 负责处理重返市场、团队、工位、月开销、活动与事件。结算时避免在正向遍历员工集合时删人，且只处理仍在职的员工。

## 决策反馈

`game/gui/job_seeker_display.lua:67` 和 `game/gui/employee_circulation/job_listing_candidate.lua:33` 提供右键菜单。两者都能打开 `developer:createEmployeeMenu(frameClass)`（4639）。它创建原版信息窗口，发送 `INFO_MENU_OPENED(frame)` 并返回窗口。事件只传窗口，若需同时拿到员工身份和窗口，可在原方法返回后加入偏好详情入口。普通邀请的 `showOfferResultPopup(title,contents,employee)`（793）已经带有候选人对象，可附加拒绝原因。仅在确有底线冲突时显示必拒，避免把普通概率落选归因于文化底线。
