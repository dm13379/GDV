do
    local project = gameProject.new(studio)
    local function contribute(category, amount, employee)
        project:addQualityPoint(category, amount, employee)
        record("quality", category, amount, employee, project:getQuality(category),
            project:getEmployeeQualityContribution(category) or 0,
            project:getFeatureQualityContribution(category) or 0, project:getTotalQuality())
    end
    contribute("graphics", 2.5, true)
    contribute("graphics", 5, false)
    contribute("sound", 1, false)
    contribute("graphics", 0.75, true)
    for _, price in ipairs(gameProject.PRICE_POINTS) do
        assert(project:setPrice(price))
        record("price", project:getPrice(), project:getScalePriceAffector())
    end
    local maximum = platformShare:getMaxGameScale()
    for scale = gameProject.SCALE_MIN, maximum do
        record("ideal", maximum, scale, project:getScaleIdealPriceAffector(maximum, scale))
    end
end

do
    local observer = {}
    local frame = 0
    local names = {"NEW_DAY", "NEW_WEEK", "NEW_MONTH", "NEW_YEAR", "NEW_TIMELINE"}
    for _, name in ipairs(names) do
        events:addFunctionReceiver(observer, function()
            record("boundary", frame, name, timeline:getTime(), timeline:getDay(),
                timeline:getWeek(), timeline:getMonth(), timeline:getYear(), studio:getFunds())
        end, timeline.EVENTS[name])
    end
    local function tick()
        frame = frame + 1
        love.update(1/60)
    end
    local function sample(action)
        tick()
        record("speed", frame, action, timeline:getSpeed(), timeline:isPaused(),
            timeline:getTime(), timeline:getPassedTime(), studio:getFunds())
    end
    for speed = 0, 5 do
        timeline:setSpeed(speed)
        sample(speed)
    end
    timeline:pause()
    sample("pause")
    timeline:resume()
    sample("resume")
    local function advance()
        while timeline:isPaused() do
            local window = assert(frameController.allFrames[frameController:getFrameCount()])
            record("choice", frame, window:getTitle(), 1, timeline:getTime(), timeline:getRealSpeed(), timeline.simulatedTime)
            assert(window:getButtons()[1]):onClick(0,0,gui.mouseKeys.LEFT)
        end
        assert(timeline:getSpeed() > 0)
        tick()
    end
    while timeline:getYear() < 1989 do advance() end
    record("year", frame, timeline:getYear(), timeline:getTime(), studio:getFunds(), studio:getLoan())
    for _, name in ipairs(names) do
        events:removeFunctionReceiver(observer, timeline.EVENTS[name])
    end
    local research = task:getData("research_task")
    research:setupResearchableTasks()
    local office = studio:getOwnedBuildings()[1]
    local grid = game.worldObject:getFloorTileGrid()
    local _, tiles = office:getTileIndexes()
    local function purchase(class, targetX, targetY)
        local preview = objects.create(class)
        local oldX, oldY = camera.mouseX, camera.mouseY
        local width, height = grid:getTileSize()
        local function point(x, y)
            camera.mouseX = ((x - 0.5) * width - camera.targetX) * camera.scaleX
            camera.mouseY = ((y - 0.5) * height - camera.targetY) * camera.scaleY
        end
        local bestX, bestY, nearest
        for _, index in ipairs(tiles) do
            local x, y = grid:convertIndexToCoordinates(index)
            point(x, y)
            local distance = (x - targetX)^2 + (y - targetY)^2
            if (not nearest or distance < nearest) and studio.expansion:canPlaceObject(preview) then
                bestX, bestY, nearest = x, y, distance
            end
        end
        point(assert(bestX, class), bestY)
        local x, y = preview:getPlacementCoordinates()
        assert(studio.expansion:attemptBuyObject(preview))
        camera.mouseX, camera.mouseY = oldX, oldY
        record("purchase", class, x, y, preview:getRotation(), studio:getFunds())
        return x, y
    end
    local employee, feature
    for _, candidate in ipairs(studio:getEmployees()) do
        record("employee", candidate:getUniqueID(), candidate:hasWorkplace(), candidate:canResearch())
        if candidate:canResearch() then
            if not candidate:hasWorkplace() then
                if #employeeAssignment:getValidStudioWorkplaces() == 0 then
                    local x, y = purchase("workplace", grid:convertIndexToCoordinates(tiles[1]))
                    local desks = office:getObjectsByClass("workplace")
                    local desk = desks[#desks]
                    record("desk", desk.reachable, desk.entranceValid, desk.brightEnough)
                    if not desk.brightEnough then purchase("light_source", x, y) end
                end
                if not candidate:hasWorkplace() then
                    record("assign_workplace", candidate:getUniqueID(), employeeAssignment:assignEmployeeToFreeWorkplace(candidate))
                end
            end
            for _, item in ipairs(research:getResearchableTasks()) do
                record("eligibility", item.id, item:canResearch(candidate))
                if item:canResearch(candidate) == true then
                    employee, feature = candidate, item
                    break
                end
            end
        end
        if employee then break end
    end
    assert(feature, "No available researcher for " .. #research:getResearchableTasks() .. " features")
    local field = feature:getResearchWorkField()
    local work = game.createResearchTask(feature.id)
    employee:setTask(work)
    record("assign", frame, employee:getUniqueID(), feature.id, field, work.requiredWork, work.timeToProgress)
    local practice = task:getData("practice_skill")
    local getExperience = practice.getExperienceIncrease
    local env = getfenv(getExperience)
    local observed = setmetatable({}, {__index = env.math})
    local active
    function observed.random(low, high)
        local value = env.math.random(low, high)
        if active then record("practice_rng", frame, active, "experience", low, high, value) end
        return value
    end
    setfenv(getExperience, setmetatable({math = observed}, {__index = env, __newindex = env}))
    for _, training in ipairs(work:getTrainedSkills()) do
        local function interval(bounds)
            record("practice_rng", frame, training:getPracticeSkill(), "interval",
                bounds.min, bounds.max, string.format("%.17g", training.timeToPractice))
        end
        -- init rolls once before addTrainedSkill sets the task-specific interval.
        interval(practice.practiceInterval)
        function training:rollPracticeInterval()
            practice.rollPracticeInterval(self)
            interval(self.practiceInterval)
        end
        function training:getExperienceIncrease()
            active = self:getPracticeSkill()
            local experience = getExperience(self)
            active = nil
            return experience
        end
    end
    local function snapshot()
        record("research", frame, timeline:getTime(), work.finishedWork, work.progressTime,
            employee:getSkillLevel("development"), employee:getSkillExperience("development"),
            employee:getSkillLevel(field), employee:getSkillExperience(field), studio:isFeatureResearched(feature.id))
    end
    snapshot()
    while not studio:isFeatureResearched(feature.id) do
        local before = work.finishedWork
        advance()
        if before ~= work.finishedWork or studio:isFeatureResearched(feature.id) then snapshot() end
    end
    setfenv(getExperience, env)
end
