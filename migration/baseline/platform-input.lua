local draws = assert(io.open(os.getenv("GDS_PLATFORM") .. ".input", "w"))
local daily = assert(io.open(os.getenv("GDS_PLATFORM") .. ".daily", "w"))
local create = platformShare.createFakeGame
local add = platformShare.addPlatformToList
local recipients
function platformShare:addPlatformToList(platform, data)
    if recipients then recipients[#recipients + 1] = platform:getID() end
    return add(self, platform, data)
end
function platformShare:createFakeGame(...)
    recipients = {}
    local data = create(self, ...)
    assert(draws:write(string.format("%.17g|%d|%s|%s|%s\n", data.time, data.rating,
        data.theme, data.genre, table.concat(recipients, "|"))))
    assert(draws:flush())
    recipients = nil
    return data
end

local update = platformShare.updateAttractiveness
function platformShare:updateAttractiveness()
    update(self)
    for _, platform in ipairs(self:getOnMarketPlatforms()) do
        local id = platform:getID()
        assert(daily:write(string.format("%.17g|%s|%.17g|%.17g|%.17g|%.17g\n", timeline.curTime,
            id, platform:getPlatformAttractiveness(), self:getBasePlatformAttractiveness(id),
            platform:getAttractiveness(), platform:getMarketShare())))
    end
    assert(daily:flush())
end
