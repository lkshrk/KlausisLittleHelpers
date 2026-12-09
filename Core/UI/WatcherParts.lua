local _, ns = ...
local UI = ns.UI

local P = {}
UI.WatcherParts = P

P.PAD, P.LINE_HEIGHT = 6, 14
local PAD, LINE_HEIGHT, BAR_HEIGHT, BAR_GAP = P.PAD, P.LINE_HEIGHT, 6, 4

local parent, drag, bar, titleButton, hint, hintFrame
local headerStrings = {}

function P.Setup(frame, dragHandlers)
    parent, drag = frame, dragHandlers
end

function P.Draggable(f)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", drag.start)
    f:SetScript("OnDragStop", drag.stop)
end

function P.ActionTooltip(owner, verb, detail)
    local lines = { { left = verb, gold = true } }
    if type(detail) == "table" then
        for _, text in ipairs(detail) do lines[#lines + 1] = { left = text, grey = true } end
    else
        lines[2] = { left = detail, grey = true }
    end
    UI.ShowLinesTooltip(owner, lines)
end

function P.TooltipLines(list)
    local out = {}
    for i, l in ipairs(list or {}) do out[i] = { left = l[1], color = l[2] or "white" } end
    return out
end

local function HideTip() UI.HideTooltip() end

function P.MouseFrame(kind)
    local m = _G.CreateFrame(kind or "Frame", nil, parent)
    P.Draggable(m)
    UI.HoverWash(m)
    m:SetScript("OnEnter", function(self) UI.ShowLinesTooltip(self, P.TooltipLines(self.lines)) end)
    m:SetScript("OnLeave", HideTip)
    return m
end

function P.ItemLine()
    local m = P.MouseFrame("Button")
    m:SetScript("OnEnter", function(self) UI.ShowItemTooltip(self, self.itemID, self.lines) end)
    return m
end

function P.Cover(m, y)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
    m:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, -y)
    m:SetHeight(LINE_HEIGHT)
    m:Show()
end

local function StandingBar()
    local b = UI.ProgressBar(parent, { height = BAR_HEIGHT })
    P.Draggable(b)
    b:SetScript("OnEnter", function(self)
        local v = self.view
        local lines = { { left = v.name, gold = true }, { left = v.standingText } }
        if (v.projected or 0) > (v.cur or 0) then
            lines[3] = { left = "+" .. UI.FormatNumber(v.projected - v.cur) .. " from held items" }
        end
        UI.ShowLinesTooltip(self, lines)
    end)
    b:SetScript("OnLeave", HideTip)
    return b
end

local function TitleButton()
    local b = _G.CreateFrame("Button", nil, parent)
    P.Draggable(b)
    UI.HoverWash(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, mouseButton) self.mode.titleClick(self, mouseButton) end)
    b:SetScript("OnEnter", function(self)
        local mode = self.mode
        if mode.titleVerb then P.ActionTooltip(self, mode.titleVerb, mode.titleDetail) end
    end)
    b:SetScript("OnLeave", HideTip)
    return b
end

function P.DrawBar(view, y)
    if not view then
        if bar then bar:Hide() end
        return y
    end
    bar = bar or StandingBar()
    parent.bar = bar
    bar.view = view
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
    local r, g, b = ns.Reputation.Color(view.reaction)
    bar:SetColor(r, g, b)
    bar.track:SetColorTexture(r, g, b, UI.TRACK_ALPHA)
    bar:SetValue(view.cur, view.max)
    bar:SetProjected(view.projected)
    bar:Show()
    return y + BAR_HEIGHT + BAR_GAP
end

function P.SizeBar(width)
    if bar then bar:SetBarWidth(width - PAD * 2) end
end

function P.DrawTitle(mode, header)
    if not mode.titleClick then
        if titleButton then titleButton:Hide() end
        return
    end
    titleButton = titleButton or TitleButton()
    parent.titleButton = titleButton
    titleButton.mode = mode
    titleButton:ClearAllPoints()
    titleButton:SetPoint("LEFT", header, "LEFT", 0, 0)
    titleButton:SetSize(UI.TextWidth(header), LINE_HEIGHT)
    titleButton:Show()
end

function P.DrawHint(view, y)
    if not view then
        if hint then hint:Hide(); hintFrame:Hide() end
        return y, 0
    end
    hint = hint or UI.Style.Text(parent, "small", "grey")
    hintFrame = hintFrame or P.MouseFrame()
    parent.hint, parent.hintFrame = hint, hintFrame
    hint:SetText(view.text)
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -y)
    hint:Show()
    hintFrame.lines = view.tooltip
    P.Cover(hintFrame, y)
    return y + LINE_HEIGHT, PAD * 2 + UI.TextWidth(hint)
end

function P.HeaderWidths(texts)
    texts = texts or {}
    local widths = {}
    for j, text in ipairs(texts) do
        local fs = headerStrings[j] or UI.Style.Text(parent, "small", "grey")
        headerStrings[j] = fs
        fs:SetJustifyH("RIGHT")
        fs:SetText(text)
        widths[j] = UI.TextWidth(fs)
    end
    for j = #texts + 1, #headerStrings do headerStrings[j]:Hide() end
    parent.columnHeaders = headerStrings
    return widths
end

function P.DrawHeader(offsets, y)
    for j, x in ipairs(offsets) do
        local fs = headerStrings[j]
        if fs then
            fs:ClearAllPoints()
            fs:SetPoint("TOPRIGHT", parent, "TOPRIGHT", x, -y)
            fs:Show()
        end
    end
end
