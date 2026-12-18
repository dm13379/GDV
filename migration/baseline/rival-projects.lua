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
    for index, stage in ipairs(game:getCurrentStages()) do
        for _, work in ipairs(stage:getTasks()) do
            emit("task", day, id, uid, index, work:getTaskType(), work:getFinishedWork(), work:getRequiredWork())
        end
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
