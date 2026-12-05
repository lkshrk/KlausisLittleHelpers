local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local LINE_HEIGHT = 18
local MARK_W, MARK_GAP, TAG_GAP = 11, 3, 6
local DIM_ALPHA = 0.72

local function Line(list, i)
    local line = list.lines[i]
    if line then return line end
    local S = R.UI.Style
    local y = -(i - 1) * LINE_HEIGHT
    line = S.Text(list, "caption")
    line:SetPoint("TOPLEFT", list, "TOPLEFT", MARK_W + MARK_GAP, y - 3)
    line:SetWordWrap(false)
    line.mark = list:CreateTexture(nil, "ARTWORK")
    local native = UI.Textures.Apply(line.mark, "stepDone")
    if not native then UI.Textures.Apply(line.mark, "met") end
    line.mark:SetSize(native and 9 or MARK_W, native and 11 or MARK_W)
    line.mark:SetPoint("TOPLEFT", list, "TOPLEFT", 0, y - 3)
    line.arrow = S.Font(list, "GameFontNormalSmall", "gold")
    line.arrow:SetText(">")
    line.arrow:SetPoint("TOPLEFT", list, "TOPLEFT", 1, y - 3)
    line.tag = S.Font(list, "GameFontNormalSmall", "gold")
    line.tag:SetText("THIS")
    line.tag:SetPoint("LEFT", line, "RIGHT", TAG_GAP, 0)
    list.lines[i] = line
    return line
end

function R.UI.ChainList(parent)
    local list = CreateFrame("Frame", nil, parent)
    list.lines = {}

    function list:Update(steps, width)
        for i, step in ipairs(steps) do
            local line = Line(self, i)
            local current, done = step.state == "current", step.state == "done"
            line.mark:SetShown(done)
            line.arrow:SetShown(current)
            line:SetAlpha(current and 1 or DIM_ALPHA)
            line:SetText(i .. ". " .. (step.name or ""))
            local avail = width - MARK_W - MARK_GAP - (current and (UI.TextWidth(line.tag) + TAG_GAP) or 0)
            line:SetWidth(math.max(0, math.min(UI.TextWidth(line), avail)))
            line.tag:SetShown(current)
            line:Show()
        end
        for i = #steps + 1, #self.lines do
            local line = self.lines[i]
            line:Hide(); line.tag:Hide(); line.mark:Hide(); line.arrow:Hide()
        end
        local height = #steps * LINE_HEIGHT
        self:SetSize(width, height)
        return height
    end

    return list
end
