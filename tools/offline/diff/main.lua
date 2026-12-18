assert(love.filesystem.getSaveDirectory():find(os.getenv("APPDATA"):gsub("\\","/"),1,true)==1)
local time = os.time
os.time = function(t)
    if t then return time(t) end
    return 1609459200
end
math.randomseed(os.time())
love.math.setRandomSeed(os.time())
love.filesystem.load("original_main.lua")()
record("main",GAME_VERSION)
function love.run()
    if love.load then love.load(arg) end
    record("load",love.graphics.getDimensions())
    for i=1,360 do
        love.event.pump()
        love.update(1/60)
        if i==1 or i==180 or i==360 then
            love.graphics.clear()
            love.draw()
            love.graphics.present()
            record("frame",i,curTime,frameTime,splash.active,game.mainState ~= nil)
        end
    end

    assert(game.mainState)
    if os.getenv("GDS_PHASE") == "restart" then
        local path = game.getSaveFileName("roundtrip")
        local preview = assert(game.readSavePreview(game.getPreviewFile(path)))
        love.filesystem.load("reload_probe.lua")(path, preview)
        game.returnToMainMenu()
        record("menu",game.curGametype==nil,game.worldObject==nil)
        game.quit()
        record("complete")
        return
    end
    love.filesystem.modEnvInitializer(os.getenv("GDS_MOD"),"mod example")("main")
    record("mod","loaded")
    local listener = {}
    events:addFunctionReceiver(listener,function(_,time)
        record("time",time,timeline:getDay(),timeline:getWeek(),timeline:getMonth(),timeline:getYear())
    end,timeline.EVENTS.TIME_SET)
    timeline:setTime(239)
    local history = financeHistory.new()
    history:onStartNewGame()
    history:changeValue(nil,"loans",1000)
    history:changeValue(nil,"paychecks",-235)
    record("history",history:getValue(nil,"loans"),history:getValue(nil,"paychecks"))
    timeline:setTime(241)
    history:beginNewMonth()
    history:changeValue(nil,"loans",-500)
    game.gameData.finishedCampaigns = {story_mode=1}
    game.saveGameData()
    game.gameData = nil
    game.loadGameData()
    record("campaign",game.gameData.finishedCampaigns.story_mode)
    local bitser = require("engine/bitser")
    assert(love.filesystem.write("history.dat",love.math.compress(bitser.dumps(history:save()),"lz4")))
    local restored = financeHistory.new()
    restored:load(bitser.loads(love.math.decompress(assert(love.filesystem.read("history.dat")),"lz4")))
    record("restored",restored:getValue(12,"loans"),restored:getValue(12,"paychecks"),restored:getValue(nil,"loans"))
    events:removeFunctionReceiver(listener,timeline.EVENTS.TIME_SET)
    game.createNewGameMenu()
    local display = gui.create("GametypeDisplay")
    display:setSize(485,420)
    local mode = game.GAME_TYPES_BY_ID.freeplay
    display:setCurrentGametype(mode)
    mode:setSelectedMap(1)
    mode:setStartingYear(1)
    mode:begin()
    game.setDesiredDifficulty("normal")
    game.startNewGame()
    while loadingScreen:isActive() do
        love.update(1/60)
        love.graphics.clear()
        love.draw()
        love.graphics.present()
    end
    assert(loadingScreen:attemptGoToGame())
    record("world",game.curGametype.id,studio:getFunds(),timeline:getTime())
    studio:deductFunds(4200,false,"marketing")
    record("marketing",studio:getFunds(),studio.financeHistory:getValue(nil,"marketing"))
    studio:addFunds(12500,false,"contracts")
    record("contracts",studio:getFunds(),studio.financeHistory:getValue(nil,"contracts"))
    events:addFunctionReceiver(listener,function()
        record("day",timeline:getTime(),timeline:getDay(),studio:getFunds())
    end,timeline.EVENTS.NEW_DAY)
    record("naming",frameController.allFrames[frameController:getFrameCount()]:getTitle())
    studio:createNameConfirmationPopup("Prowfish")
    frameController.allFrames[frameController:getFrameCount()]:getButtons()[1]:onClick(0,0,gui.mouseKeys.LEFT)
    record("studio",studio:getName(),frameController:getFrameCount(),timeline:isPaused())
    if timeline:getSpeed() ~= 1 then timeline:setSpeed(1) end
    for i=1,120 do timeline:progress(1/60) end
    record("progress",timeline:getTime(),timeline:getPassedTime(),studio:getFunds(),timeline:isPaused(),timeline:getSpeed())
    events:removeFunctionReceiver(listener,timeline.EVENTS.NEW_DAY)
    local function confirmPopup()
        local frame = frameController.allFrames[frameController:getFrameCount()]
        record("popup",frame:getTitle())
        local buttons = frame:getButtons()
        assert(#buttons==1)
        buttons[1]:onClick(0,0,gui.mouseKeys.LEFT)
    end
    while timeline:isPaused() do confirmPopup() end
    record("remaining",frameController:getFrameCount(),timeline:isPaused())
    timeline:setSpeed(0)
    love.filesystem.load("save_probe.lua")()
    math.randomseed(os.time())
    love.math.setRandomSeed(os.time())
    studio:changeLoan(50000)
    record("loan",studio:getFunds(),studio:getLoan(),studio.financeHistory:getValue(nil,"loans"))
    timeline:setSpeed(1)
    for i=1,3400 do
        local month = timeline:getMonth()
        love.update(1/60)
        if month ~= timeline:getMonth() then
            record("month",month,studio:getFunds(),studio:getMonthlyCostAmount(),studio.financeHistory:getValue(month,"loans"))
        end
        while timeline:isPaused() do confirmPopup() end
    end
    record("end",timeline:getTime(),studio:getFunds(),studio:getLoan(),timeline:getMonth())
    assert(timeline:getMonth()==3)
    game.returnToMainMenu()
    record("menu",game.curGametype==nil,game.worldObject==nil)
    game.quit()
    record("complete")
end

