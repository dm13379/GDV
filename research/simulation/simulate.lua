local dir = "research/simulation/"
local model = dofile("mods/CorporateCulture/files/cc_model.lua")
local seed, count = 19372, 8192
local function csv(name, header)
    local file = assert(io.open(dir .. name .. ".csv", "wb"))
    file:write(header, "\n")
    return function(...)
        if select("#", ...) == 0 then return assert(file:close()) end
        local row = {...}
        for i, v in ipairs(row) do
            if type(v) == "number" then row[i] = string.format("%.6f", v) end
        end
        assert(file:write(table.concat(row, ","), "\n"))
    end
end

local function population(distribution, commitment, strict)
    local people = {}
    for i = 1, count do
        people[i] = model.employee(seed + i, distribution, commitment, strict)
    end
    return people
end

local baseline = population()
local function group(p)
    return 2 * p.main - (p.ideal[p.main] < 0 and 1 or 0)
end

local function candidates(c, pool, method, threshold)
    local accepted, blocked = 0, 0
    local groups = {0,0,0,0,0,0,0,0}
    for _, p in ipairs(pool) do
        local ok, conflict = model.accept(c, p, method, threshold)
        if ok then
            accepted = accepted + 1
            local k = group(p)
            groups[k] = groups[k] + 1
        elseif conflict then
            blocked = blocked + 1
        end
    end
    for i = 1, 8 do groups[i] = groups[i] / #pool end
    return accepted / #pool, blocked / #pool, groups
end

local routes = {}
for n = 0, 624 do
    local c, kind = {}, "mixed"
    local total = 0
    for i = 1, 4 do
        c[i] = math.floor(n / 5 ^ (i - 1)) % 5 / 2 - 1
        total = total + math.abs(c[i])
    end
    if total == 0 then kind = "neutral" elseif total == 4 then kind = "extreme" end
    routes[#routes+1] = {culture = c, kind = kind, key = table.concat(c, "/")}
end

local out = csv("routes", "variant,route,kind,accept,hard_block,fan_multiplier")
local composition = csv("composition", "route,kind,group,employees_per_candidate,fans_per_original_gain")
local summary = csv("summary", "variant,kind,min_accept,mean_accept,max_accept,best_route,min_fans,mean_fans,max_fans")
local function experiment(name, pool, method, threshold, exponent, source)
    local stats = {neutral={}, mixed={}, extreme={}}
    for _, route in ipairs(routes) do
        local c = route.culture
        local a, b, groups
        if source or exponent then
            a,b = route.accept,route.blocked
        else
            a, b, groups = candidates(c, pool, method, threshold)
        end
        local f, shares = model.audience(c, exponent, source)
        out(name, route.key, route.kind, a, b, f)
        if name == "base" then
            route.accept, route.blocked = a, b
            for i = 1, 8 do composition(route.key, route.kind, tostring(i), groups[i], shares[i]) end
        end
        local s = stats[route.kind]
        s.n = (s.n or 0) + 1
        s.accept, s.fans = (s.accept or 0) + a, (s.fans or 0) + f
        s.min, s.low, s.high = math.min(s.min or 1,a), math.min(s.low or 1,f), math.max(s.high or 0,f)
        if not s.max or s.max < a then s.max, s.best = a, route.key end
    end
    for _, kind in ipairs({"neutral","mixed","extreme"}) do
        local s = stats[kind]
        summary(name,kind,s.min,s.accept/s.n,s.max,s.best,s.low,s.fans/s.n,s.high)
    end
end
experiment("base",baseline)
local sweep = csv("sweep","variant,magnitude,accept,hard_block")
local function scan(name, pool, threshold)
    for step = 0,100 do
        local a,b = 0,0
        for _, r in ipairs(routes) do
            if r.kind == "extreme" then
                local c = {}
                for i = 1,4 do c[i] = r.culture[i] * step / 100 end
                local accepted,blocked = candidates(c,pool,nil,threshold)
                a,b = a+accepted,b+blocked
            end
        end
        sweep(name,step/100,a/16,b/16)
    end
end
scan("base",baseline)
scan("threshold_40",baseline,0.4)
scan("threshold_60",baseline,0.6)
local split = population(nil,nil,0.1)
experiment("split",split)
scan("split",split)
sweep()
experiment("direction",baseline,"direction")
experiment("distance",baseline,"distance")
experiment("polar",population("polar"))
experiment("moderate",population("moderate"))
experiment("commit_30",population(nil,0.3))
experiment("commit_70",population(nil,0.7))
experiment("threshold_40",baseline,nil,0.4)
experiment("threshold_60",baseline,nil,0.6)
experiment("fan_concave",baseline,nil,nil,0.5)
experiment("fan_convex",baseline,nil,nil,2)
experiment("popularity",baseline,nil,nil,nil,"popularity")
experiment("review",baseline,nil,nil,nil,"review")
out()
composition()
summary()

local switch = csv("switch", "from,to,staff_hard,staff_soft_only,fans_hard,fans_soft_decline")
local retention = csv("retention", "from,to,week,staff_loss_grace4,staff_loss_grace8,staff_loss_grace12,fan_loss_rate02,fan_loss_rate05,fan_loss_rate10")
local scenarios = {{1,1,1,1},{-1,-1,-1,-1},{0,0,0,0},{1,0,-0.5,0.5},{0.5,0.5,0.5,0.5}}
for _, a in ipairs(scenarios) do
    local staff = {}
    for _, p in ipairs(split) do
        if model.accept(a,p) then staff[#staff+1] = p end
    end
    local total, old = model.audience(a)
    for _, b in ipairs(scenarios) do
        local stay, hard = candidates(b,staff)
        local _, new, conflict = model.audience(b)
        local lost, weaker = 0, 0
        for k = 1, 8 do
            if conflict[k] then lost = lost + old[k]
            else weaker = weaker + math.max(0,old[k]-new[k]) end
        end
        switch(table.concat(a,"/"),table.concat(b,"/"),hard,1-stay-hard,lost/total,weaker/total)
        for week = 4,12,4 do
            local losses = {}
            for grace = 4,12,4 do
                losses[#losses+1] = week >= grace and hard or 0
            end
            for _, rate in ipairs({0.02,0.05,0.10}) do
                losses[#losses+1] = (1-(1-rate)^week) * lost/total
            end
            retention(table.concat(a,"/"),table.concat(b,"/"),tostring(week),unpack(losses))
        end
    end
end
switch()
retention()

-- Compare the same intended choices against their rounded counterparts.
local quant = csv("resolution","levels,accept,decision_flips,fan_mix_tv,mean_axis_error,hard_flips,soft_flips")
local state = seed
local function draw()
    state = state * 48271 % 2147483647
    return state / 2147483647
end
local samples = 256
local choices = {}
for j = 1, samples do choices[j] = {draw()*2-1,draw()*2-1,draw()*2-1,draw()*2-1} end
for _, levels in ipairs({3,5,0}) do
    local accepted, flips, tv, err = 0,0,0,0
    local hard = 0
    for _, raw in ipairs(choices) do
        local c = {}
        for i = 1,4 do
            c[i] = levels == 0 and raw[i] or math.floor(raw[i]*(levels-1)/2+0.5)*2/(levels-1)
            err = err + math.abs(c[i]-raw[i])
        end
        for _, p in ipairs(baseline) do
            local ok, conflict = model.accept(c,p)
            local original, rawConflict = model.accept(raw,p)
            if ok then accepted = accepted + 1 end
            if ok ~= original then
                flips = flips + 1
                if conflict or rawConflict then hard = hard + 1 end
            end
        end
        local _, actual = model.audience(c)
        local _, ideal = model.audience(raw)
        for i = 1,8 do tv = tv + math.abs(actual[i]-ideal[i])/2 end
    end
    quant(levels == 0 and "continuous" or tostring(levels),accepted/samples/count,flips/samples/count,tv/samples,err/samples/4,hard/samples/count,(flips-hard)/samples/count)
end
quant()
