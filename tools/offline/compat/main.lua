local fs = love.filesystem
local dir = os.getenv("APPDATA"):gsub("\\","/").."/"
assert(fs.getSaveDirectory():find(dir,1,true)==1)
assert(fs.createDirectory("savegames"))
local function import(file, target)
    local f = io.open(dir..file,"rb")
    if f then
        local bytes = f:read("*a")
        f:close()
        assert(fs.write(target or file,bytes))
        return bytes
    end
end
local settings = import("user_settings.cfg")
import("sound.cfg")
import("gamedata.gdsd")
local path = "savegames/input.gds"
assert(import("input.gds",path))
local hasPreview = import("input.gds_preview",path.."_preview") ~= nil

local output, originalPrint = {}, print
function print(message,...)
    if message == "other file loaded!" or message == "example mod main.lua was loaded successfully!" then
        table.insert(output,message)
    end
    return originalPrint(message,...)
end
assert(fs.load("original_main.lua"))()

function love.run()
    if love.load then love.load(arg) end
    for i=1,360 do
        love.event.pump()
        love.update(1/60)
    end
    assert(game.mainState)
    if not fs.loadedModDirectories[1] then
        record("paths",fs.getWorkingDirectory(),fs.getSourceBaseDirectory(),fs.isFused())
        record("discovery",fs.isDirectory(BASE_GAME_FOLDER.."mods"),unpack(fs.failedLoadModDirectories))
    end
    record("mod",fs.loadedModDirectories[1],unpack(output))
    assert(fs.loadedModDirectories[1]=="mod example")
    assert(output[1]=="other file loaded!" and output[2]=="example mod main.lua was loaded successfully!")
    local selection = gui.create("SaveGameSelectionButton")
    selection:setFile("input.gds",game.SAVE_DIRECTORY)
    local preview = selection.previewData
    assert(hasPreview == (preview ~= nil))
    local mods = preview and preview.activeModData
    local ids = 0
    for _,data in ipairs(mods or {}) do
        if data[2] then ids = ids + 1 end
    end
    local allowed = selection:verifyActiveMods()
    record("preview",hasPreview,"references",mods and #mods,"ids",ids,"warning",not allowed)
    if ids > 0 then assert(not allowed) end
    if not preview then assert(allowed) end
    if not allowed then
        local popup = frameController.allFrames[frameController:getFrameCount()]
        popup:getButtons()[2]:onClick(0,0,gui.mouseKeys.LEFT)
    end
    selection:kill()
    local saved = require("engine/bitser").loads(love.math.decompress(assert(fs.read(path)),"lz4"))
    game.load(path,preview and preview.playthroughHash)
    while loadingScreen:isActive() do
        love.event.pump()
        love.update(1/60)
        love.graphics.clear()
        love.draw()
        love.graphics.present()
    end
    assert(loadingScreen:attemptGoToGame())
    record("loaded",game.curGametype.id,game.difficultyID,studio:getFunds(),#studio:getEmployees(),timeline:getTime())
    assert(game.curGametype.id==saved.gametype.id and game.difficultyID==(saved.difficulty or "normal"))
    assert(studio:getFunds()==saved.studio.funds and #studio:getEmployees()==#saved.studio.employees)
    assert(timeline:getTime()==saved.timeline.curTime)
    if saved.achievements then
        for id,value in pairs(saved.achievements.progress) do
            assert(game.legacyAchievements.progress[id]==value)
        end
    end
    if preview then
        assert(preview.funds==studio:getFunds() and preview.gameTime==timeline:getTime())
        assert(preview.employeeCount==#studio:getEmployees())
    end
    game.returnToMainMenu()
    game.quit()
    if settings then assert(fs.read("user_settings.cfg")==settings) end
    record("complete")
end
