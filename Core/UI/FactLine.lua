local _, ns = ...
local UI = ns.UI

local HEIGHT, GAP = 22, 8

local function Fit(line)
    local labelW, valueW = math.max(1, UI.TextWidth(line.label)), UI.TextWidth(line.value)
    if line.lineWidth then
        local half = math.max(1, math.floor((line.lineWidth - GAP) / 2))
        labelW = math.min(labelW, half)
        valueW = math.min(valueW, line.lineWidth - labelW - GAP)
    end
    line.label:SetWidth(labelW)
    line.value:SetWidth(math.max(1, valueW))
end

local function Tip(line)
    local parts = {}
    for _, fs in ipairs({ line.label, line.value }) do
        if UI.IsCut(fs) then parts[#parts + 1] = fs:GetText() end
    end
    if #parts > 0 then UI.ShowTooltip(line, table.concat(parts, "\n")) else UI.HideTooltip() end
end

function UI.FactLine(parent)
    local S = UI.Style
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(HEIGHT)
    line:EnableMouse(true)

    line.label = S.Text(line, "small", "grey")
    line.label:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.label:SetWordWrap(false)
    line.label:SetJustifyH("LEFT")
    line.value = S.Text(line, "body", "white")
    line.value:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    line.value:SetWordWrap(false)
    line.value:SetJustifyH("RIGHT")

    line:SetScript("OnEnter", function(self)
        self.hover = true
        Tip(self)
    end)
    line:SetScript("OnLeave", function(self)
        self.hover = false
        UI.HideTooltip()
    end)
    line:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)

    function line:SetFact(label, value, colorName)
        self.label:SetText(label or "")
        S.SetText(self.value, "body", "white")
        self.value:SetJustifyH("RIGHT")
        if type(colorName) == "string" then self.value:SetTextColor(S.Color(colorName)) end
        self.value:SetText(value ~= nil and tostring(value) or "")
        Fit(self)
        if self.hover then Tip(self) end
    end

    function line:SetLineWidth(w)
        self.lineWidth = w
        self:SetWidth(w)
        Fit(self)
        if self.hover then Tip(self) end
    end

    line.SetRowWidth = line.SetLineWidth

    return line
end
