local out = assert(io.open("trace.txt", "wb"))
local function probe()
    require("engine.vector")
    local a, b = vector(7, 11), vector(3, 5)
    local add = getmetatable(a).__add
    local breakpoint = require("breakpoint")
    breakpoint(add, tonumber(os.getenv("GDS_BREAK_LINE")), function(source, line, vars)
        out:write(source, ":", line, " a=(", vars.a.x, ",", vars.a.y,
                  ") b=(", vars.b.x, ",", vars.b.y, ")\n")
    end)
    local sum = a + b
    out:write("result=(", sum.x, ",", sum.y, ") same=", tostring(sum == a), "\n")
end

local ok, err = xpcall(probe, debug.traceback)
if not ok then out:write(err, "\n") end
assert(out:close())
os.exit(ok and 0 or 1)
