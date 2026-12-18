local model = require("model")
local probe = {model = model}
game.cultureExperiment = probe

local chance = employeeCirculation.getAcceptChance
function employeeCirculation:getAcceptChance(candidate)
    local p = candidate:getFact("cultureExperiment")
    if p and probe.culture and not model.accept(probe.culture, p) then return 0 end
    return chance(self, candidate)
end

local review = gameProject.addReviewRatingReputation
function gameProject:addReviewRatingReputation(...)
    local before = studio:getReputation()
    review(self, ...)
    probe.raw = studio:getReputation() - before
    if self.owner == studio and probe.culture and probe.raw > 0 then
        local rate, groups = model.audience(probe.culture, nil, "review")
        probe.groups = {}
        for i, weight in ipairs(groups) do
            probe.groups[i] = probe.raw * weight
        end
        local delta = math.round(probe.raw * rate) - probe.raw
        if delta > 0 then studio:increaseReputation(delta)
        elseif delta < 0 then studio:decreaseReputation(-delta) end
    end
end
