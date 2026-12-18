local log = assert(io.open(os.getenv("GDS_PLATFORM") .. ".projects", "w"))
local function emit(kind, ...)
    assert(log:write(kind))
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        assert(log:write("|", type(value) == "number" and string.format("%.17g", value) or tostring(value)))
    end
    assert(log:write("\n"))
end

local function snapshot(company, game, kind)
    local day, id, uid = timeline:getTime(), company:getID(), game:getUniqueID()
    emit(kind, day, id, uid, game:getStage(), game:getScale(), game:getTotalFinishedWork(),
        game:getTotalRequiredWork(), game:isDone(), table.concat(game:getTargetPlatforms(), ","))
    for _, employee in ipairs(company:getEmployees()) do
        emit("role", day, id, uid, employee:getUniqueID(), employee:getRole())
    end
    for index, stage in ipairs(game:getCurrentStages()) do
        for _, work in ipairs(stage:getTasks()) do
            emit("task", day, id, uid, index, work:getTaskType(), work:getFinishedWork(), work:getRequiredWork())
        end
    end
    assert(log:flush())
end

local function boosts(company, phase)
    local team = company.team
    local fields = {}
    for _, employee in ipairs(company.activeEmployees) do
        local work = employee:getTask()
        if work and work.workField then fields[work.workField] = true end
    end
    for _, skill in ipairs(skills.registered) do
        local field = skill.id
        if fields[field] then
            emit("boost", timeline:getTime(), company:getID(), phase, field,
                team:getSkillDevSpeedAffector(field), team.activeDevSpeedBoosts[field],
                team.employeeDevSpeedBoosts[field])
            local sums, roles = {}, {}
            for _, employee in ipairs(company:getEmployees()) do
                local role = employee:getRole()
                if not sums[role] then
                    roles[#roles + 1] = role
                    sums[role] = {0, 0}
                end
                local value = employee:getSkillDevBoost(field) - 1
                sums[role][1] = sums[role][1] + value
                if not team.busyEmployees[employee] then sums[role][2] = sums[role][2] + value end
            end
            for _, role in ipairs(roles) do
                emit("role_boost", timeline:getTime(), company:getID(), phase, field,
                    role, sums[role][1], sums[role][2])
            end
        end
    end
    assert(log:flush())
end

function observeRivalBoosts(phase)
    for _, company in ipairs(rivalGameCompanies:getCompanies()) do boosts(company, phase) end
end

local function loadState(company, phase)
    local team = company.team
    local available, busy, loading = 0, 0, 0
    for _, employee in ipairs(team.members) do
        if employee:isAvailable() then available = available + 1 end
        if team.busyEmployees[employee] then busy = busy + 1 end
        if employee._loading then loading = loading + 1 end
    end
    for _, skill in ipairs(skills.registered) do
        local id = skill.id
        emit("load_team", timeline:getTime(), company:getID(), phase, id,
            team.realDevSpeedBoosts[id], team.activeDevSpeedBoosts[id], team.employeeDevSpeedBoosts[id],
            #team.members, available, busy, loading)
    end
end

local build = team.buildSkillDevSpeedAffectors
function team:buildSkillDevSpeedAffectors(...)
    build(self, ...)
    if self.owner and self.owner.team == self and self.owner._loading then
        loadState(self.owner, "built")
    end
end
local post = team.postLoad
function team:postLoad(...)
    post(self, ...)
    if self.owner.team == self then loadState(self.owner, "assigned") end
end
local loaded = developer.postLoad
function developer:postLoad(...)
    loaded(self, ...)
    local company = self:getEmployer()
    if not company:isPlayer() and company.employees[#company.employees] == self then
        loadState(company, "available")
    end
end

local newDay = rivalGameCompany.handleNewDay
function rivalGameCompany:handleNewDay(...)
    newDay(self, ...)
    local game = self:getCurrentProject()
    if not game then return end
    local day, id, uid = timeline:getTime(), self:getID(), game:getUniqueID()
    emit("daily", day, id, uid, #self.activeEmployees, game:getTotalFinishedWork())
    for _, employee in ipairs(self.activeEmployees) do
        local work = employee:getTask()
        local field = work and work.workField
        emit("active", day, id, uid, employee:getUniqueID(), employee:getRole(),
            work and work:getTaskType(), work and work.finishedWork, field,
            field and employee:getSkillLevel(field), work and work.progressValue,
            work and work.progressTime, work and employee.familiarity[work.familiarityID],
            work and work.progressDelay, field and employee:getSkillDevBoost(field))
    end
    boosts(self, "daily")
end

local handle = rivalGameCompany.handleEvent
function rivalGameCompany:handleEvent(event, ...)
    handle(self, event, ...)
    if event == timeline.EVENTS.NEW_WEEK and self:getCurrentProject() then
        snapshot(self, self:getCurrentProject(), "week")
    end
end

local release = rivalGameCompany.releaseGameProject
function rivalGameCompany:releaseGameProject()
    local game = self:getCurrentProject()
    snapshot(self, game, "releasing")
    release(self)
    emit("released", timeline:getTime(), self:getID(), game:getUniqueID(), game:getReleaseDate())
    assert(log:flush())
end
