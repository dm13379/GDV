-- Order: creative, business focus, pricing, management. Positive is the right pole.
local M = {}

function M.employee(seed, distribution, commitment, strict)
    local state = seed
    local function draw()
        state = state * 48271 % 2147483647
        return state / 2147483647
    end
    -- Scatter consecutive employee IDs before drawing the primary concern.
    draw()
    draw()
    local main = math.floor(draw() * 4) + 1
    local p = {ideal = {}, weight = {}, floor = {}, main = main}
    for i = 1, 4 do
        local sign = draw() < 0.5 and -1 or 1
        local magnitude = draw()
        if i == main or distribution == "polar" then
            magnitude = 1
        elseif distribution == "moderate" then
            magnitude = magnitude * 0.5
        end
        p.ideal[i] = sign * magnitude
        p.weight[i] = i == main and 2 or 1
        p.floor[i] = -1
    end
    local limit = draw()
    p.floor[main] = limit < (strict or 0) and 1 or
        (limit < (commitment or 0.5) and 0.5 or (limit < 0.8 and 0 or -1))
    return p
end

function M.accept(c, p, method, threshold)
    local score, total, conflict = 0, 0
    for i = 1, 4 do
        local target, w = p.ideal[i], p.weight[i]
        local match
        if method == "direction" then
            match = (1 + c[i] * target) / 2
        else
            match = 1 - math.abs(c[i] - target) / 2
        end
        score, total = score + match * w, total + w
        if (target < 0 and -c[i] or c[i]) < p.floor[i] then
            conflict = conflict or i
        end
    end
    if method == "distance" or method == "direction" then
        conflict = nil
    end
    score = score / total
    return not conflict and score >= (threshold or 0.5), conflict, score
end

-- Normalize each group against neutral. Only the focus axis has a channel skew.
local focus = {popularity = -0.5, review = 0.5}
function M.audience(c, exponent, source)
    local total, shares, conflict = 0, {}, {}
    local skew = source and assert(focus[source]) or 0
    for i = 1, 4 do
        for sign = -1, 1, 2 do
            local affinity = 1 + sign * c[i]
            local k = #shares + 1
            local prior = i == 2 and (1 + sign * skew) / 8 or 1 / 8
            shares[k] = prior * affinity ^ (exponent or 1)
            conflict[k] = affinity == 0
            total = total + shares[k]
        end
    end
    return total, shares, conflict
end

return M
