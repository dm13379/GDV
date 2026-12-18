function love.load()
    local fs = love.filesystem
    local out = assert(io.open("probe.txt","w"))
    local function log(...)
        out:write(table.concat({...}," "), "\n")
        out:flush()
    end
    log(love.getVersion())
    log(jit.version, jit.arch, "steam", type(steam))
    log(fs.getSaveDirectory(), fs.getSource(), fs.getWorkingDirectory())
    log(type(fs.getCurrentDirectory),type(fs.setCurrentDirectory),type(fs.clearCurrentDirectory))
    log(type(love.graphics.newImage),type(love.keyboard.isDown),type(love.audio.newSource))
    local thread = love.thread.newThread([[
        love.thread.getChannel("jit"):push(jit.version)
    ]])
    thread:start()
    thread:wait()
    assert(not thread:getError(),thread:getError())
    log(love.thread.getChannel("jit"):pop())
    if fs.getCurrentDirectory then
        local mod = assert(os.getenv("GDS_MOD"))
        local dirs = fs.getCurrentDirectory()
        for _,path in ipairs(dirs) do fs.clearCurrentDirectory(path) end
        fs.setCurrentDirectory(mod)
        log("mod main.lua", #assert(fs.read("main.lua")))
        fs.clearCurrentDirectory(mod)
        for _,path in ipairs(dirs) do fs.setCurrentDirectory(path) end
        log("restored", #assert(fs.read("main.lua")))
    end
    out:close()
    love.event.quit()
end
