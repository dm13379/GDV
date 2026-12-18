local bit = require("bit")
-- LuaJIT v1 stripped dumps store prototypes in postorder. Split before constants.
local function sections(bytes)
    local pos = 6
    local function uleb()
        local n, multiplier = 0, 1
        repeat
            local digit = bytes:byte(pos)
            pos = pos + 1
            n = n + digit % 128 * multiplier
            multiplier = multiplier * 128
        until digit < 128
        return n
    end
    local protos = {}
    while true do
        local size = uleb()
        if size == 0 then return protos end
        local start, limit = pos, pos + size
        local nup = bytes:byte(pos + 3)
        pos = pos + 4
        uleb()
        uleb()
        local count = uleb()
        local finish = pos + count * 4
        protos[#protos + 1] = {
            header = bytes:sub(start, pos - 1),
            code = bytes:sub(pos, finish - 1),
            upvalues = bytes:sub(finish, finish + nup * 2 - 1),
            constants = bytes:sub(finish + nup * 2, limit - 1)
        }
        pos = limit
    end
end

local function diagnose(a, b)
    local x, y = sections(a), sections(b)
    if #x ~= #y then return "prototype-count" end
    local changes = {}
    for i, original in ipairs(x) do
        local other = y[i]
        if #original.code ~= #other.code then return "instruction-count" end
        for field, value in pairs(original) do
            if value ~= other[field] then changes[field] = true end
        end
    end
    if changes.code then
        for i, original in ipairs(x) do
            for pc = 1, #original.code, 4 do
                if original.code:byte(pc) ~= y[i].code:byte(pc) then return "opcode" end
            end
        end
        return "operands"
    end
    if changes.header then return "header" end
    if changes.upvalues then return "upvalues" end
    assert(changes.constants)
    return "constants-only"
end

local function save(path, bytes)
    local f = assert(io.open(path, "wb"))
    assert(f:write(bytes))
    assert(f:close())
end

local function compare(path, source, output)
    local mode = os.getenv("GDS_EQUIV_MODE")
    local candidate, err = loadfile(source, mode == "reload" and "b" or "t")
    if not candidate then
        return "compile-error", err
    end
    if mode == "compile" then
        save(output, string.dump(candidate))
        return "compiled", source
    end
    local original = assert(loadfile("baseline/" .. path, "b"))
    local a, b = string.dump(original, true), string.dump(candidate, true)
    assert(bit.band(a:byte(5), 2) == 2 and bit.band(b:byte(5), 2) == 2,
           "runtime did not strip debug information")
    if a == b then
        return "equivalent", #a
    end
    save(output, string.dump(candidate))
    if os.getenv("GDS_EQUIV_DUMP") then
        save(source .. ".original", a)
        save(source .. ".compiled", b)
        save(source .. ".debug", string.dump(candidate))
    end
    local pos = 1
    while a:byte(pos) == b:byte(pos) do pos = pos + 1 end
    return "different", pos, diagnose(a, b)
end

local function run(out, dir)
    out:write(jit.version, "\n")
    local i = 0
    for pair in io.lines(dir .. "/inputs") do
        local path, source = pair:match("^(.-)\t(.+)$")
        local status, detail, reason = compare(path, source, dir .. "/" .. i)
        i = i + 1
        out:write(status, "\t", tostring(detail):gsub("[%c]", " "), "\t", reason or "", "\n")
    end
end

local dir = assert(os.getenv("GDS_EQUIV_DIR"))
local out = assert(io.open(dir .. "/results", "wb"))
local ok, err = xpcall(function() run(out, dir) end, debug.traceback)
if not ok then out:write(err, "\n") end
assert(out:close())
os.exit(ok and 0 or 1)
