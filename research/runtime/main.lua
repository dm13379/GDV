local fs = love.filesystem
assert(fs.getSaveDirectory():find(os.getenv("APPDATA"):gsub("\\", "/"), 1, true) == 1)
local time = os.time
os.time = function(t)
    if t then return time(t) end
    return 1609459200
end
local function seed(n)
    math.randomseed(n)
    love.math.setRandomSeed(n)
end
seed(os.time())
fs.load("original_main.lua")()

local function frame(screenshot)
    love.event.pump()
    love.update(1 / 60)
    love.graphics.clear()
    love.draw()
    if screenshot then
        local image = love.graphics.newScreenshot():encode("png")
        local file = assert(io.open(screenshot .. ".png", "wb"))
        file:write(image:getString())
        file:close()
    end
    love.graphics.present()
end

local function enter()
    while loadingScreen:isActive() do frame() end
    assert(loadingScreen:attemptGoToGame())
end

local function newGame()
    game.createNewGameMenu()
    local display = gui.create("GametypeDisplay")
    display:setSize(485, 420)
    local mode = game.GAME_TYPES_BY_ID.freeplay
    display:setCurrentGametype(mode)
    mode:setSelectedMap(1)
    mode:setStartingYear(1)
    mode:begin()
    game.setDesiredDifficulty("normal")
    game.startNewGame()
    enter()
    studio:createNameConfirmationPopup("Culture Lab")
    frameController.allFrames[frameController:getFrameCount()]:getButtons()[1]:onClick(0, 0, gui.mouseKeys.LEFT)
    while timeline:isPaused() do
        local buttons = frameController.allFrames[frameController:getFrameCount()]:getButtons()
        assert(#buttons == 1)
        buttons[1]:onClick(0, 0, gui.mouseKeys.LEFT)
    end
    timeline:setSpeed(0)
    frame()
end

local function snapshot(name)
    local path = game.getSaveFileName(name or "culture")
    local preview = game.getPreviewFile(path)
    game.beginSaving(path)
    frame()
    while not fs.exists(preview) do
        local err = game.GAME_SAVER_THREAD:getError()
        if err then error(err) end
        love.event.pump()
        love.timer.sleep(0.01)
    end
    return path, assert(game.readSavePreview(preview))
end

function love.run()
    if love.load then love.load(arg) end
    for i = 1, 360 do
        love.event.pump()
        love.update(1 / 60)
    end
    frame()
    record("loaded", GAME_VERSION, jit.version, fs.loadedMods)
    assert(fs.loadedMods == 1)
    newGame()
    if fs.exists("acceptance.lua") then
        fs.load("acceptance.lua")(frame, snapshot, enter, seed)
        game.returnToMainMenu()
        game.quit()
        record("complete")
        return
    end
    local probe = assert(game.cultureExperiment, "probe not loaded")
    local pool = employeeCirculation
    local seekers = pool:getJobSeekers()
    local best = assert(seekers[1])
    for _, candidate in ipairs(seekers) do
        if pool:getAcceptChance(candidate) > pool:getAcceptChance(best) then best = candidate end
    end
    local profile = probe.model.employee(1, nil, nil, 0.1)
    best:setFact("cultureExperiment", profile)
    local function signature(p)
        return p.main .. "/" .. table.concat(p.ideal, ",") .. "/" .. table.concat(p.weight, ",") .. "/" .. table.concat(p.floor, ",")
    end
    record("save", game.curGametype.id, #seekers, studio:getFunds(), signature(profile))
    local path, preview = snapshot()
    local function trial(name, culture, roll)
        probe.culture = culture
        game.load(path, preview.playthroughHash)
        enter()
        assert(preview.funds == studio:getFunds() and preview.employeeCount == #studio:getEmployees())
        local candidate
        for _, person in ipairs(pool:getJobSeekers()) do
            local saved = person:getFact("cultureExperiment")
            if saved then
                assert(signature(saved) == signature(profile))
                candidate = person
            end
        end
        local chance = pool:getAcceptChance(assert(candidate))
        pool:offerJob(candidate)
        seed(roll)
        pool:handleEvent(timeline.EVENTS.NEW_DAY)
        local hires = #studio:getEmployees() - preview.employeeCount
        local hiredCandidate = false
        for _, employee in ipairs(studio:getEmployees()) do
            if employee == candidate then hiredCandidate = true end
        end
        assert(hiredCandidate == (hires == 1))
        local project = gameProject.new(studio)
        project.realRating, project.reviewRatingRepMult, project.reviewRepGainScaler = 10, 1, 1
        local before = studio:getReputation()
        seed(2026)
        project:addReviewRatingReputation(10, 1)
        local gain = studio:getReputation() - before
        record(name, roll, chance, hires, probe.raw, gain, unpack(probe.groups or {}))
        return hires, gain
    end
    record("route", "seed", "chance", "hires", "review_raw", "reputation_gain",
        "copy", "original", "promotion", "quality", "microtransactions", "purchase", "overtime", "freedom")
    local roll, hired, base = 0
    repeat
        roll = roll + 1
        hired, base = trial("vanilla", nil, roll)
    until hired == 1
    local opposite = {}
    for i, v in ipairs(profile.ideal) do opposite[i] = -v end
    assert(trial("aligned", profile.ideal, roll) == 1)
    assert(trial("opposed", opposite, roll) == 0)
    local _, neutral = trial("neutral", {0, 0, 0, 0}, roll)
    local _, left = trial("left", {-1, -1, -1, -1}, roll)
    local _, right = trial("right", {1, 1, 1, 1}, roll)
    assert(left < base and neutral == base and right > base)
    game.returnToMainMenu()
    game.quit()
    record("complete")
end
