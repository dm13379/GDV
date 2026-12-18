local C = CorporateCulture

C.labels = {
    {"抄袭", "原创"},
    {"宣传", "品质"},
    {"氪金", "买断"},
    {"加班", "自由"}
}

local function newState()
    return {axes = {0, 0, 0, 0}, fans = {0, 0, 0, 0, 0, 0, 0, 0}}
end

local state = newState()

function C.state()
    return state
end

function C.setAxes(axes)
    state.axes = {axes[1], axes[2], axes[3], axes[4]}
end

function C.profile(employee)
    local profile = employee:getFact("corporateCulture")
    if not profile then
        local seed = employee:getUniqueID() % 2147483646 + 1
        profile = C.model.employee(seed, nil, nil, 0.1)
        employee:setFact("corporateCulture", profile)
    end
    return profile
end

function C.match(employee)
    return C.model.accept(state.axes, C.profile(employee))
end

eventBoxText:registerNew({
    id = "corporate_culture",
    getText = function(self, message)
        return message
    end
})

-- 原版按数组末尾追加 saveData 的返回值。让即时通知不进存档，
-- 避免卸载后原版读档查找已不存在的文字类型。
gui.register("CorporateCultureNotice", {
    saveData = function()
        return nil
    end
}, "EventBoxElement")

function C.notify(text)
    game.addToEventBox("corporate_culture", "公司文化 · " .. text, 1, "CorporateCultureNotice")
end

local init = studio.init
function studio:init(...)
    state = newState()
    return init(self, ...)
end

local save = studio.save
function studio:save(...)
    local data = save(self, ...)
    data.corporateCulture = state
    return data
end

local load = studio.load
function studio:load(data, ...)
    -- 原版读取期间会重设声望，等它完成后再恢复粉丝账目。
    load(self, data, ...)
    state = data.corporateCulture or newState()
end

local handleEvent = studio.handleEvent
function studio:handleEvent(event, ...)
    handleEvent(self, event, ...)
    if event == timeline.EVENTS.NEW_WEEK then
        C.employeeWeek()
        C.fanWeek()
    end
end
