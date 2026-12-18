local C = CorporateCulture
local dimensions = {"创作理念", "经营重心", "商业模式", "管理理念"}

local function showValues(employee, scroll)
    local profile = C.profile(employee)
    local accepted, conflict, score = C.match(employee)
    local category = gui.create("Category")
    category:setFont(fonts.get("pix24"))
    category:setText(string.format("公司文化    契合度 %d%%", math.floor(score * 100)))
    scroll:addItem(category, 1)
    category:assumeScrollbar(scroll)

    local function row(text, warning)
        local panel = gui.create("GradientPanel")
        panel:setSize(470, 25)
        panel:setFont("pix20")
        panel:setText(text)
        if warning then
            panel:setTextColor(color(255, 202, 96, 255))
        end
        category:addItem(panel, true, true)
    end

    local current = C.state().axes
    for axis, title in ipairs(dimensions) do
        local ideal, value = profile.ideal[axis], current[axis]
        local labels = C.labels[axis]
        local direction = labels[ideal < 0 and 1 or 2]
        local actual = value == 0 and "中立" or
            (math.abs(value) == 1 and "" or "偏") .. labels[value < 0 and 1 or 2]
        row(string.format("%s    %s %d%%    权重 %d    公司 %s",
            title, direction, math.floor(math.abs(ideal) * 100 + 0.5), profile.weight[axis], actual),
            conflict == axis)
    end
    local main = profile.main
    row(profile.floor[main] == -1 and "无硬性底线" or "底线    " .. C.conflictReason(employee, main), conflict)
    if employee:getEmployer() == studio then
        if accepted then
            row("文化契合，动力恢复正常")
        else
            row(string.format("动力恢复至原来的 %d%%", math.floor(score * 100)), true)
            if conflict then
                row(string.format("已连续冲突 %d 周，满 8 周将离职", C.weeks(employee)), true)
            end
        end
    elseif C.hasOverride(employee) then
        row("本次工作邀请按原版特殊规则判定")
    elseif accepted then
        row("符合文化要求，是否加入仍取决于原版条件")
    else
        row(conflict and "触碰底线，将拒绝加入" or "契合度低于 50%，将拒绝加入", true)
    end
end

-- 招聘、广告应聘和在职员工共用这个原版详情窗口。
local createEmployeeMenu = developer.createEmployeeMenu
function developer:createEmployeeMenu(frameClass)
    local frame = createEmployeeMenu(self, frameClass)
    if not self:isPlayerCharacter() then
        for _, child in ipairs(frame:getChildren()) do
            if child:getClass() == "ScrollbarPanel" then
                showValues(self, child)
                break
            end
        end
    end
    return frame
end
