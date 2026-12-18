local log = assert(io.open(os.getenv("GDS_PLATFORM") .. ".bribes", "w"))
local handle = rivalGameCompany.handleEvent
local active, choice, roll
local function observe(fn, name, capture)
    local env = getfenv(fn)
    local observed = setmetatable({}, {__index = env.math})
    observed[name] = function(...)
        local value = env.math[name](...)
        if active then capture(value) end
        return value
    end
    setfenv(fn, setmetatable({math = observed}, {__index = env, __newindex = env}))
end
observe(handle, "random", function(index)
    local selected = review:getReviewers()[index]
    choice = {index, selected:getID(), not not selected:getBribeChancesRevealed(), active:getReputation()}
end)
observe(reviewer.attemptRevealFakeBribe, "randomf", function(value)
    roll = string.format("%.17g", value)
end)

function rivalGameCompany:handleEvent(event, ...)
    if event ~= timeline.EVENTS.NEW_MONTH then return handle(self, event, ...) end
    active, choice, roll = self, nil, nil
    handle(self, event, ...)
    active = nil
    local after = self:getReputation()
    local before = choice and choice[4] or after
    local project = choice ~= nil or not not self:getCurrentProject()
    local already = not choice and not not self.bribeRevealed
    assert(log:write(string.format("%.17g|%s|%s|%s|%s|%s|%s|%s|%.17g|%.17g|%s\n",
        timeline:getTime(), self:getID(), choice and choice[2] or "", choice and choice[1] or "",
        roll or "", tostring(project), tostring(choice and choice[3] or false),
        tostring(already), before, after, tostring(not not self.bribeRevealed))))
    assert(log:flush())
end
