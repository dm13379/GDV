local frame, snapshot, enter, seed = ...
local C = assert(game.CorporateCulture)
local requested = assert(love.filesystem.read("language"))
record("language", translation.currentLanguage)
assert(translation.currentLanguage == requested, "Game did not load requested language: " .. requested)
local pool = employeeCirculation
local function near(a, b)
    assert(math.abs(a - b) < 0.00001, tostring(a) .. " differs from " .. tostring(b))
end

local function click(control)
    control:onClick(0, 0, gui.mouseKeys.LEFT)
end

local function capture(name)
    for i = 1, 60 do frame() end
    frame(name)
end

local function choose(axes, screenshot)
    click(game.topHUD.reputationDisplay)
    local window = frameController.allFrames[frameController:getFrameCount()]
    for axis, value in ipairs(axes) do
        click(window.ccChoices[axis][3 + 2 * value])
    end
    frame()
    if screenshot then capture(screenshot) end
    click(window.ccApply)
    for i, value in ipairs(axes) do assert(C.state().axes[i] == value) end
    frame()
end

local function signature(p)
    return p.main .. "/" .. table.concat(p.ideal, ",") .. "/" .. table.concat(p.weight, ",") .. "/" .. table.concat(p.floor, ",")
end

local function reload(path, preview)
    game.load(path, preview.playthroughHash)
    enter()
    timeline:setSpeed(0)
    assert(studio:getFunds() == preview.funds and #studio:getEmployees() == preview.employeeCount)
end

local function employed(employee)
    for _, person in ipairs(studio:getEmployees()) do
        if employee == person then return true end
    end
    return false
end

local best, highest
for _, person in ipairs(pool:getJobSeekers()) do
    local p = C.profile(person)
    if p.floor[p.main] > -1 then
        local aligned = {}
        for i, value in ipairs(p.ideal) do aligned[i] = math.round(value * 2) / 2 end
        C.setAxes(aligned)
        local chance = pool:getAcceptChance(person)
        if not highest or chance > highest then
            best, highest = person, chance
        end
    end
end
assert(best and highest > 1)
local profile = C.profile(best)
local aligned, opposed = {}, {}
for i, value in ipairs(profile.ideal) do
    aligned[i] = math.round(value * 2) / 2
    opposed[i] = aligned[i] == 0 and 0 or -aligned[i]
end
local neutral = {0, 0, 0, 0}
C.setAxes(neutral)
record("profile", signature(profile), highest)
local path, preview = snapshot()

local function audience(name, axes)
    reload(path, preview)
    choose(axes, name)
    local project = gameProject.new(studio)
    local rep = studio:getReputation()
    local gain, popularity = project:increasePopularity(1000, true)
    assert(gain > 0 and popularity > 0)
    near(gain, studio:getReputation() - rep)
    project.realRating, project.reviewRatingRepMult, project.reviewRepGainScaler = 10, 1, 1
    seed(2026)
    project:addReviewRatingReputation(10, 1)
    local reviewGain = studio:getReputation() - rep - gain
    local fans = C.state().fans
    local sum = 0
    for _, count in ipairs(fans) do sum = sum + count end
    near(sum, gain + reviewGain)
    record(name, gain, reviewGain, unpack(fans))
    if axes[1] > 0 then assert(fans[1] == 0 and fans[2] > 0)
    else assert(fans[2] == 0 and fans[1] > 0) end
    return gain, reviewGain
end

local promotion, leftReview = audience("promotion", {-1, -1, -1, -1})
local quality, rightReview = audience("quality", {1, 1, 1, 1})
assert(promotion > quality and rightReview > leftReview)
local count = C.state().fans[2]
choose({-0.5, 1, 1, 1}, "retention")
local rep = studio:getReputation()
C.fanWeek()
near(C.state().fans[2], count * 0.975)
near(rep - studio:getReputation(), count * 0.025)
C.setAxes({-1, 1, 1, 1})
C.fanWeek()
near(C.state().fans[2], count * 0.975 * 0.95)
C.setAxes({1, 1, 1, 1})
C.fanWeek()
near(C.state().fans[2], count * 0.975 * 0.95)
record("retention", count, C.state().fans[2], rep - studio:getReputation())
capture("fan-report")

local function recruit(axes, roll)
    reload(path, preview)
    C.setAxes(axes)
    local candidate
    for _, seeker in ipairs(pool:getJobSeekers()) do
        if signature(C.profile(seeker)) == signature(profile) then candidate = seeker end
    end
    local chance = pool:getAcceptChance(assert(candidate))
    if chance == 0 then
        local info = candidate:createEmployeeMenu()
        capture("candidate")
        info:kill()
    end
    pool:offerJob(candidate)
    seed(roll)
    pool:handleEvent(timeline.EVENTS.NEW_DAY)
    record("offer", roll, table.concat(axes, ","), chance, employed(candidate))
    return candidate
end

local roll, person = 0
repeat
    roll = roll + 1
    person = recruit(aligned, roll)
until employed(person)
assert(not employed(recruit(opposed, roll)))
person = recruit(aligned, roll)
assert(employed(person))
local info = person:createEmployeeMenu()
frame()
capture("employee")
info:kill()
local project = gameProject.new(studio)
project:increasePopularity(1000, true)
local normal = person:getNewDayDriveChange()
C.setAxes(opposed)
local reduced = person:getNewDayDriveChange()
assert(reduced < normal)
studio:handleEvent(timeline.EVENTS.NEW_WEEK)
assert(C.weeks(person) == 1)
record("drive", normal, reduced, C.weeks(person))
local fans = table.concat(C.state().fans, ",")
local companyPath, saved = snapshot("conflict")
C.setAxes(neutral)
reload(companyPath, saved)
assert(table.concat(C.state().fans, ",") == fans)
assert(table.concat(C.state().axes, ",") == table.concat(opposed, ","))
person = nil
for _, employee in ipairs(studio:getNonPlayerCharacterEmployees()) do
    if signature(C.profile(employee)) == signature(profile) then person = employee end
end
assert(person and C.weeks(person) == 1)
C.setAxes(aligned)
studio:handleEvent(timeline.EVENTS.NEW_WEEK)
assert(C.weeks(person) == 0 and employed(person))
record("restored", fans, C.weeks(person))
C.setAxes(opposed)
for week = 1, 8 do
    studio:handleEvent(timeline.EVENTS.NEW_WEEK)
    record("conflict", week, C.weeks(person), employed(person))
    assert(employed(person) == (week < 8))
    if week < 8 then assert(C.weeks(person) == week) end
end
local funds = studio:getFunds()
studio:deductFunds(4200, false, "marketing")
studio:addFunds(12500, false, "contracts")
assert(studio:getFunds() == funds + 8300)
record("business", funds, studio:getFunds(), #studio:getEmployees())
capture("notices")
reload(companyPath, saved)
local week = timeline:getWeek()
timeline:setSpeed(1)
while timeline:getWeek() == week do
    while timeline:isPaused() do
        local window = frameController.allFrames[frameController:getFrameCount()]
        local buttons = window:getButtons()
        assert(#buttons == 1, window:getTitle())
        click(buttons[1])
    end
    love.update(1 / 60)
end
timeline:setSpeed(0)
local worker = studio:getNonPlayerCharacterEmployees()[1]
record("timeline", week, timeline:getWeek(), C.weeks(worker), studio:getFunds())
assert(C.weeks(worker) == 2)
frame()
