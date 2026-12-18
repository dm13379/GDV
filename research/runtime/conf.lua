function record(...)
    local file = assert(io.open(os.getenv("GDS_TRACE"), "a"))
    for i = 1, select("#", ...) do
        if i > 1 then file:write("\t") end
        file:write(tostring(select(i, ...)))
    end
    file:write("\n")
    file:close()
end

function love.errhand(message)
    record("error", debug.traceback(message, 2))
    os.exit(1)
end

love.filesystem.load("original_conf.lua")()
local configure = love.conf
function love.conf(t)
    configure(t)
    t.identity = "culture-probe"
end
