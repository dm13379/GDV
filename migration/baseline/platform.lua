local log = assert(io.open(os.getenv("GDS_PLATFORM"), "w"))
local function emit(kind, ...)
    assert(log:write(kind))
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        assert(log:write("|", type(value) == "number" and string.format("%.17g", value) or tostring(value)))
    end
    assert(log:write("\n"))
    assert(log:flush())
end

for _, platform in ipairs(platformShare:getOnMarketPlatforms()) do
    emit("platform", platform:getID(), platform:getMarketShare())
end

-- Only observe direct draws by the manufacturer handler. randomf can draw internally.
local handle = consoleManufacturers.handleEvent
local env = getfenv(handle)
local observed = setmetatable({}, {__index = env.math})
function observed.random(low, high)
    local value = env.math.random(low, high)
    emit(low == 1 and "roll" or "duration", low, high, value)
    return value
end
function observed.randomf(low, high)
    local value = env.math.randomf(low, high)
    emit("boost", low, high, value)
    return value
end
setfenv(handle, setmetatable({math = observed}, {__index = env, __newindex = env}))
function consoleManufacturers:handleEvent(event, ...)
    if event == timeline.EVENTS.NEW_WEEK then
        emit("week", timeline:getTime(), platformShare.totalUsers, platformShare:getFreeShare())
        for _, manufacturer in ipairs(self.manufacturers) do
            local latest = manufacturer:getMostRecentPlatform()
            emit("manufacturer", manufacturer:getID(), manufacturer:getHealth(),
                manufacturer:getAdvertisementCooldown(), latest and latest:getID() or "")
        end
    end
    return handle(self, event, ...)
end
