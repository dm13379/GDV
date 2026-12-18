local C = CorporateCulture
local T = C.text
local accent = color(255, 218, 125, 255)
local muted = color(186, 212, 232, 255)

function C.openCulture()
    local frame = gui.create("Frame")
    frame:setSize(736, 510)
    frame:setFont("pix24")
    frame:setTitle(T("Corporate Culture", "公司文化"))
    frame:center()

    local function label(x, y, text, tint, font)
        local item = gui.create("Label", frame)
        item:setFont(font or "bh18")
        item:setText(text)
        item:setTextColor(tint or game.UI_COLORS.WHITE)
        item:setPos(_S(x), _S(y))
        return item
    end

    local function button(x, y, width, text, action)
        local item = gui.create("Button", frame)
        item:setSize(width, 32)
        item:setFont(T("bh16", "bh20"))
        item:setText(text)
        item:setPos(_S(x), _S(y))
        item.postClick = action
        return item
    end

    local current = C.state()
    local draft = {unpack(current.axes)}
    local choices, groups = {}, {}
    frame.ccChoices = choices
    label(18, 40, T("Priorities", "经营取向"), accent, "bh20")
    label(131, 41, T("Choose one option per row, then apply your changes.", "选择各行的档位，确认后生效。"), muted)
    local hiring = label(18, 235, "", accent, "bh20")
    local staff = label(18, 264, "")
    label(18, 290, T("Poor fit slows drive recovery. Staff quit after 8 weeks of unmet requirements.",
        "不合会减慢动力恢复。连续 8 周触碰底线，员工将主动离职。"), muted)
    local gain = label(18, 329, "", accent, "bh20")
    local loss = label(18, 417, "")
    label(18, 466, T("Weekly loss per opposing group: 2.5% for a lean, 5% for full.",
        "反向半档每周流失 2.5%，完全反向流失 5%。"), muted, "bh16")

    local function refresh()
        local hired, total, unhappy, critical = 0, 0, 0, 0
        for _, person in ipairs(employeeCirculation:getJobSeekers()) do
            total = total + 1
            if C.model.accept(draft, C.profile(person)) then hired = hired + 1 end
        end
        for _, person in ipairs(studio:getNonPlayerCharacterEmployees()) do
            local ok, conflict = C.model.accept(draft, C.profile(person))
            if not ok then unhappy = unhappy + 1 end
            if conflict then critical = critical + 1 end
        end
        hiring:setText(string.format(T("Hiring  /  Cultural fit among job seekers: %d of %d",
            "人才  /  当前求职者中 %d 人通过文化筛选，共 %d 人"), hired, total))
        staff:setText(string.format(T("Staff with a poor fit: %d     At risk of quitting: %d",
            "在职员工中 %d 人文化不合，其中 %d 人触碰底线。"), unhappy, critical))
        local promotion = C.model.audience(draft, nil, "popularity")
        local reviews = C.model.audience(draft, nil, "review")
        gain:setText(string.format(T("Fans  /  Reputation from popularity %+.2f%%     Reviews %+.2f%%",
            "粉丝  /  人气声望 %+.2f%%     评测声望 %+.2f%%"), (promotion-1)*100, (reviews-1)*100))
        local lost = 0
        for i, value in ipairs(draft) do
            for j, option in ipairs(choices[i]) do
                local selected = value == (j-3)/2
                option:setPanelFillColor(selected and color(50, 124, 101, 255) or option.skinPanelFillColor)
                option:setTextFillColor(selected and accent or option.skinTextFillColor)
                option:queueSpriteUpdate()
            end
            for side = 1, 2 do
                local k = (i-1)*2 + side
                local count = current.fans[k]
                local rate = math.max(0, value * (3-2*side)) * 0.05
                lost = lost + rate * count
                groups[k]:setText(C.label(i, side) .. "  " .. string.roundtobignumber(math.round(count)))
                groups[k]:setTextColor(rate > 0 and game.UI_COLORS.RED or game.UI_COLORS.WHITE)
            end
        end
        loss:setText(string.format(T("Groups in red disagree. Expected reputation loss next week: %.1f",
            "红色群体与新取向冲突。按当前余额，预计下周流失 %.1f 点声望。"), lost))
    end

    for i = 1, 4 do
        local y = 72 + (i-1)*38
        label(18, y+5, C.dimension(i), muted)
        choices[i] = {}
        for j = 1, 5 do
            local text = C.choice(i, (j-3)/2)
            choices[i][j] = button(118 + (j-1)*121, y, 116, text, function()
                draft[i] = (j-3)/2
                refresh()
            end)
        end
        for side = 1, 2 do
            groups[(i-1)*2+side] = label(18+(i-1)*177, 361+(side-1)*25, "")
        end
    end
    button(484, 462, 104, T("Cancel", "取消"), function() frame:kill() end)
    frame.ccApply = button(596, 462, 122, T("Apply", "确认文化"), function()
        C.setAxes(draft)
        frame:kill()
        C.notify(T("Changes applied. Click the reputation bar to adjust your culture at any time.",
            "公司文化已确认。点击顶部声望栏可随时调整。"))
    end)
    refresh()
    frameController:push(frame)
    return frame
end

local reputation = gui.getElementType("HUDReputationDisplay")
local update = reputation._updateText
function reputation:_updateText()
    update(self)
    local caption = tostring(self.text) .. T("  Culture", "  文化")
    if self.textFont:getWidth(caption) < _S(124, self.scaler) then
        self.text = caption
    end
end

local describe = reputation.setupDescbox
function reputation:setupDescbox()
    describe(self)
    self.descBox:addText(T("Click to adjust your culture and preview how staff and fans will react.",
        "点击调整公司文化，查看员工和粉丝的反应。"), "bh18", accent, 0, 450)
end

function reputation:onClicked()
    self:killDescBox()
    C.openCulture()
end
