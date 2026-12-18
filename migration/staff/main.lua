-- Reproduce the original equal-key ordering with the bundled LuaJIT.
local function source(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

function love.load()
    local skills = source("standalone/project/game/developer/basic_skills.lua")
    local roles = source("standalone/editable/game/developer/roles.lua")
    local profiler = source("standalone/editable/game/developer/attribute_profiler.lua")
    local rate = assert(roles:match('id = "jackofalltrades".-skillAdvanceModifier = ({.-})'))
    local modifiers = assert(loadstring("return " .. rate))()
    local sort = assert(profiler:match("local function sortAdvanceModifiers.-\nend"))
    local compare = assert(loadstring(sort .. "\nreturn sortAdvanceModifiers"))()
    local ranked = {}
    for symbol in skills:gmatch("skills:registerNew%((%w+)%)") do
        local id = assert(skills:match(symbol .. '%.id = "(%w+)"'))
        table.insert(ranked, {id=id, modifier=modifiers[id] or 1})
    end
    table.sort(ranked, compare)
    local output = assert(io.open("migration/staff/ranking.txt", "w"))
    for _, item in ipairs(ranked) do
        output:write(item.id, " ", item.modifier, "\n")
    end
    output:close()
    love.event.quit()
end
