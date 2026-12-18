local C = CorporateCulture
local T = C.text
local conflictWeeks = "corporateCultureConflictWeeks"

function C.conflictReason(employee, axis)
    if not axis then
        return T("Culture fit below 50%", "整体文化契合度低于 50%")
    end
    local profile = C.profile(employee)
    local value = C.label(axis, profile.ideal[axis] < 0 and 1 or 2)
    local limit = profile.floor[axis]
    if limit == 0 then
        return T("Neutral or toward " .. value, "不能背离「" .. value .. "」")
    end
    return T((limit == 1 and "Full commitment to " or "At least a lean toward ") .. value,
        (limit == 1 and "必须坚持「" or "至少要偏向「") .. value .. "」")
end

local function refusal(employee)
    local accepted, axis = C.match(employee)
    if not accepted then
        return string.format(T("%s declined. %s.", "%s 拒绝加入，%s。"), employee:getFullName(), C.conflictReason(employee, axis))
    end
end

function C.hasOverride(employee)
    return employeeCirculation.acceptChanceOverride or employee:getFact(employeeCirculation.ALWAYS_ACCEPT_JOB_OFFER_FACT)
end

-- 普通邀请与收购转签共用同一个概率入口，原版负责后续掷骰。
local getAcceptChance = employeeCirculation.getAcceptChance
function employeeCirculation:getAcceptChance(employee)
    if not C.hasOverride(employee) and not C.match(employee) then
        return 0
    end
    return getAcceptChance(self, employee)
end

local showOfferResultPopup = employeeCirculation.showOfferResultPopup
function employeeCirculation:showOfferResultPopup(title, contents, employee)
    if not C.hasOverride(employee) then
        local reason = refusal(employee)
        if reason then
            contents = reason
        end
    end
    return showOfferResultPopup(self, title, contents, employee)
end

local acceptListingCandidate = employeeCirculation.acceptListingCandidate
function employeeCirculation:acceptListingCandidate(search, employee)
    local reason = refusal(employee)
    if reason then
        self:refuseListingCandidate(search, employee)
        C.notify(reason)
        return
    end
    return acceptListingCandidate(self, search, employee)
end

local acceptCandidate = employeeCirculation.acceptCandidate
function employeeCirculation:acceptCandidate(employee)
    local reason = refusal(employee)
    if reason then
        table.removeObject(self.pendingCandidates, employee)
        employee:remove()
        events:fire(self.EVENTS.CANDIDATE_REFUSED, employee, nil)
        C.notify(reason)
        return
    end
    return acceptCandidate(self, employee)
end

-- 玩家挖人时，原版先取成功率，再执行关系、冷却与队列处理。
local getStealAttemptChance = developer.getStealAttemptChance
function developer:getStealAttemptChance(extraMoney)
    if self:getEmployer() ~= studio and not C.match(self) then
        return 0
    end
    return getStealAttemptChance(self, extraMoney)
end

local onPlayerStealFail = rivalGameCompany.onPlayerStealFail
function rivalGameCompany:onPlayerStealFail(employee, chance)
    local reason = refusal(employee)
    if reason then
        C.notify(reason)
    end
    return onPlayerStealFail(self, employee, chance)
end

local getNewDayDriveChange = developer.getNewDayDriveChange
function developer:getNewDayDriveChange()
    local recovery = getNewDayDriveChange(self)
    if self:getEmployer() == studio and not self:isPlayerCharacter() then
        local accepted, _, score = C.match(self)
        if not accepted then
            return recovery * score
        end
    end
    return recovery
end

function C.weeks(employee)
    return employee:getFact(conflictWeeks) or 0
end

local postLeaveStudio = developer.postLeaveStudio
function developer:postLeaveStudio()
    self:removeFact(conflictWeeks)
    return postLeaveStudio(self)
end

function C.employeeWeek()
    local employees = studio:getNonPlayerCharacterEmployees()
    local notices = {}
    for i = #employees, 1, -1 do
        local employee = employees[i]
        local _, axis = C.match(employee)
        if axis then
            local weeks = C.weeks(employee) + 1
            employee:setFact(conflictWeeks, weeks)
            if weeks >= 8 then
                notices[#notices + 1] = employee:getFullName() .. T(" quit after eight weeks of cultural conflict.", " 因连续八周触碰文化底线而离职。")
                studio:fireEmployee(employee, studio.EMPLOYEE_LEAVE_REASONS.LEFT)
            elseif weeks == 1 or weeks == 7 then
                notices[#notices + 1] = string.format(T(
                    weeks == 7 and "%s will quit next week unless you change course. Required: %s." or
                        "%s will quit in seven weeks unless you change course. Required: %s.",
                    "%s %s，若不调整，将在 " .. (8 - weeks) .. " 周后离职。"),
                    employee:getFullName(), C.conflictReason(employee, axis))
            end
        else
            employee:removeFact(conflictWeeks)
        end
    end
    if #notices > 0 then
        C.notify(table.concat(notices, "\n"))
    end
end
