local C = CorporateCulture
local T = C.text

local function showValues(employee, scroll)
    local profile = C.profile(employee)
    local accepted, conflict, score = C.match(employee)
    local category = gui.create("Category")
    category:setFont(fonts.get("pix24"))
    category:setText(string.format(T("Corporate Culture    %d%% fit", "公司文化    契合度 %d%%"), math.floor(score * 100)))
    scroll:addItem(category, 1)
    category:assumeScrollbar(scroll)

    local function row(text, warning)
        local panel = gui.create("GradientPanel")
        panel:setSize(470, 25)
        panel:setFont(T("bh16", "pix20"))
        panel:setText(text)
        if warning then
            panel:setTextColor(color(255, 202, 96, 255))
        end
        category:addItem(panel, true, true)
    end

    local current = C.state().axes
    for axis = 1, 4 do
        local ideal, value = profile.ideal[axis], current[axis]
        local direction = C.label(axis, ideal < 0 and 1 or 2)
        row(string.format(T("%s   %s %d%%   Weight %d   Studio: %s", "%s    %s %d%%    权重 %d    公司 %s"),
            C.dimension(axis), direction, math.floor(math.abs(ideal) * 100 + 0.5), profile.weight[axis], C.choice(axis, value)),
            conflict == axis)
    end
    local main = profile.main
    row(profile.floor[main] == -1 and T("No firm requirement", "无硬性底线") or T("Required: ", "底线    ") .. C.conflictReason(employee, main), conflict)
    if employee:getEmployer() == studio then
        if accepted then
            row(T("Good fit. Drive recovers normally.", "文化契合，动力恢复正常"))
        else
            row(string.format(T("Drive recovery at %d%% of normal", "动力恢复至原来的 %d%%"), math.floor(score * 100)), true)
            if conflict then
                row(string.format(T("Weeks in conflict: %d of 8 before quitting", "已连续冲突 %d 周，满 8 周将离职"), C.weeks(employee)), true)
            end
        end
    elseif C.hasOverride(employee) then
        row(T("Special hiring rules apply to this offer.", "本次工作邀请按原版特殊规则判定"))
    elseif accepted then
        row(T("Good fit. Other hiring conditions still apply.", "符合文化要求，是否加入仍取决于原版条件"))
    else
        row(conflict and T("Unmet requirement. Will decline.", "触碰底线，将拒绝加入") or
            T("Fit below 50%. Will decline.", "契合度低于 50%，将拒绝加入"), true)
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
