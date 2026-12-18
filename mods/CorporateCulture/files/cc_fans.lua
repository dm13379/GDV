local C = CorporateCulture
local increase = studio.increaseReputation
local decrease = studio.decreaseReputation
local pending

local function report(state)
    if not state.fanReport then
        state.fanReport = {review = 0, popularity = 0, difference = 0, lost = 0}
    end
    return state.fanReport
end

-- 原版的增减事件都传入正数。在发出事件前按真实损失比例冲销各组。
local function loseShare(amount)
    local total = studio:getReputation()
    if total <= 0 then return end
    local fraction = math.min(amount / total, 1)
    local state = C.state()
    local week = report(state)
    for i, count in ipairs(state.fans) do
        local lost = count * fraction
        state.fans[i] = count - lost
        week.lost = week.lost + lost
    end
end

function studio:decreaseReputation(amount)
    if amount > 0 then loseShare(amount) end
    return decrease(self, amount)
end

function studio:increaseReputation(amount)
    local entry = pending
    pending = nil
    if amount < 0 then
        loseShare(-amount)
    elseif entry and amount > 0 then
        local state = C.state()
        local rate, groups = C.model.audience(state.axes, nil, entry.source)
        for i, share in ipairs(groups) do
            state.fans[i] = state.fans[i] + amount * share
        end
        local week = report(state)
        entry.gain = amount * rate
        week[entry.source] = week[entry.source] + entry.gain
        week.difference = week.difference + entry.gain - amount
        amount = entry.gain
    end
    return increase(self, amount)
end

-- 扩展包会嵌套调用本体的人气结算。每次只转换本次项目入账，避免先触发原价声望目标。
local function projectGain(original, source)
    return function(self, ...)
        if self.owner ~= studio then return original(self, ...) end
        local previous = pending
        local entry = {source = source}
        pending = entry
        local ok, gain, popularity = pcall(original, self, ...)
        pending = previous
        if not ok then error(gain, 0) end
        if source == "popularity" then
            return entry.gain or gain, popularity
        end
    end
end

gameProject.increasePopularity = projectGain(gameProject.increasePopularity, "popularity")
gameProject.addReviewRatingReputation = projectGain(gameProject.addReviewRatingReputation, "review")

function C.fanWeek()
    local state = C.state()
    local loss = 0
    for axis, value in ipairs(state.axes) do
        if value ~= 0 then
            local index = axis * 2 - (value > 0 and 1 or 0)
            local amount = state.fans[index] * math.abs(value) * 0.05
            state.fans[index] = state.fans[index] - amount
            loss = loss + amount
        end
    end
    -- 各冲突组已分别扣减，不能再对所有组分摊一次。
    if loss > 0 then decrease(studio, loss) end
    local week = report(state)
    state.fanReport = nil
    if math.round(week.popularity + week.review + week.lost + loss) > 0 then
        C.notify(string.format(C.text(
            "Weekly reputation   Popularity +%.1f   Reviews +%.1f (includes %+.1f from culture)   Regular loss %.1f   Conflict loss %.1f",
            "粉丝声望周报  人气 +%.1f  评测 +%.1f（文化调整合计 %+.1f）  常规流失 %.1f  文化冲突流失 %.1f"),
            week.popularity, week.review, week.difference, week.lost, loss))
    end
end
