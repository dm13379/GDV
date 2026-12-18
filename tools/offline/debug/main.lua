local function record(...)
    local out = assert(io.open(os.getenv("GDS_TRACE"), "ab"))
    assert(out:write(...))
    assert(out:close())
end

function love.errhand(message)
    record(debug.traceback(message, 2), "\n")
    os.exit(1)
end

assert(love.filesystem.getSaveDirectory():find(os.getenv("APPDATA"):gsub("\\","/"), 1, true) == 1)
love.filesystem.load("original_main.lua")()
function love.run()
    if love.load then love.load(arg) end
    for i = 1, 360 do
        love.event.pump()
        love.update(1/60)
        if i == 1 or i == 180 or i == 360 then
            love.graphics.clear()
            love.draw()
            love.graphics.present()
        end
    end
    assert(game.mainState)
    timeline:setTime(239)
    local history = financeHistory.new()
    history:onStartNewGame()
    history:setValue(nil, "loans", 1000)
    local breakpoint = require("breakpoint")
    breakpoint(history.changeValue, tonumber(os.getenv("GDS_BREAK_LINE")), function(source, line, vars)
        record(source, ":", line, " month=", vars.month, " id=", vars.id, " value=", vars.value,
               " before=", vars.self:getValue(vars.month, vars.id), "\n")
    end)
    history:changeValue(nil, "loans", -500)
    record("result=", history:getValue(nil, "loans"), "\n")
    game.quit()
end
