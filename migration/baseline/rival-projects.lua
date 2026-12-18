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
            work and work.progressDelay)
    end
    assert(log:flush())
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
