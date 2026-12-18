    assert(game.mainState)
    local function quote(str)
        return '"'..str:gsub('[%z\1-\31\\"]', function(c)
            if c == '\\' or c == '"' then return '\\'..c end
            return ("\\u%04x"):format(c:byte())
        end)..'"'
    end
    local function encode(value)
        local kind = type(value)
        if kind == "string" then return quote(value) end
        if kind == "number" then return ("%.17g"):format(value) end
        if kind == "boolean" then return tostring(value) end
        assert(kind == "table",kind)
        local keys, parts = {}, {}
        for key, entry in pairs(value) do
            if type(entry) ~= "function" and key ~= "baseClass" and key ~= "mtindex" then table.insert(keys, key) end
        end
        if #keys > 0 and #value == #keys then
            for i = 1,#value do parts[i] = encode(value[i]) end
            return "["..table.concat(parts,",").."]"
        end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        for i,k in ipairs(keys) do parts[i]=quote(tostring(k))..":"..encode(value[k]) end
        return "{"..table.concat(parts,",").."}"
    end
    local tasks, implementations, engineStandards, standards, order = {}, {}, {}, {}, {}
    for _, task in ipairs(taskTypes.registered) do
        if task.taskID == "game_task" then tasks[task.id]=task; table.insert(order, task.id) end
        if task.taskID == "engine_task" then
            implementations[task.id]=task.implementation
            engineStandards[task.id]={optionalForStandard=task.optionalForStandard,standardQualityMultiplier=task.standardQualityMultiplier}
        end
    end
    for _, year in ipairs(review.standardsByYear) do
        local levels = {}
        standards[year.year] = levels
        for devType, level in pairs(year.levels) do
            local ids = {}
            levels[devType] = ids
            for _, feature in ipairs(level.features) do
                assert(tasks[feature.id] or engineStandards[feature.id],feature.id)
                table.insert(ids,feature.id)
            end
        end
    end
    local file = assert(io.open("data.json","w"))
    file:write(encode({
        STANDARDS=standards, ENGINE_STANDARDS=engineStandards, TASK_ORDER=order,
        PRICE_POINTS=gameProject.PRICE_POINTS, GENRES=genres.registeredByID, THEMES=themes.registeredByID, AUDIENCES=audience.registeredByID,
        SUBGENRES=genres.subgenreMatches, TASKS=tasks, IMPLEMENTATIONS=implementations,
        NEW_CATEGORIES=gameProject.DEVELOPMENT_CATEGORIES, MMO_CATEGORIES=gameProject.MMO_DEVELOPMENT_CATEGORIES,
        OPTIONAL_CATEGORIES=gameProject.OPTIONAL_DEVELOPMENT_CATEGORIES, MANDATORY=gameProject.MANDATORY_STAGE_TASK_CATEGORIES
    }))
    file:close()
    os.exit(0)
end



