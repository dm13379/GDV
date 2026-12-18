local log = assert(io.open(os.getenv("GDS_TRACE") .. ".trends", "w"))
for _, draw in ipairs({trends.attemptStartTrend, trends.pickRandomTrend, trends.setupTrendStructure}) do
    local env = getfenv(draw)
    local observed = setmetatable({}, {__index = env.math})
    function observed.random(low, high)
        local value = env.math.random(low, high)
        assert(log:write(low, "|", high, "|", value, "\n"))
        assert(log:flush())
        return value
    end
    setfenv(draw, setmetatable({math = observed}, {__index = env, __newindex = env}))
end
