local _, ns = ...
local UI = ns.UI

local W = {}
UI.Watcher = W
local P = UI.WatcherParts

local KEY = "Watcher"
local DEFAULT_POINT = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 300, y = -250 }
local PAD, LINE_HEIGHT = P.PAD, P.LINE_HEIGHT
local MIN_WIDTH, STOP_SIZE, LABEL_GAP, DIVIDER_GAP, NAME_GAP, BUTTON_GAP, TITLE_GAP = 280, 14, 6, 4, 8, 2, 4
local COLUMN_GAP, SUB_INDENT = 8, 10
local CONTENT_TOP = PAD + LINE_HEIGHT + 1 + TITLE_GAP
local PAUSE_GLYPH, PLAY_GLYPH, ICON_SIZE = "||||", ">", 10

local modes, order = {}, {}
local labelStrings, valueStrings, nameStrings, cellStrings = {}, {}, {}, {}
local tipFrames, lineFrames = {}, {}
local sticky = {}
local frame, shown, ticker

local function Migrate(mode)
    local legacy = mode.legacyPointKey and ns.GetSettings(mode.legacyPointKey)
    if not legacy then return end
    local s, old = ns.GetSettings(KEY), legacy.point
    if s.point == nil and type(old) == "table" and old.point then
        s.point = { point = old.point, relPoint = old.relPoint, x = old.x, y = old.y }
    end
    legacy.point = nil
end

local function Point()
    local s = ns.GetSettings(KEY)
    if s.point == nil then
        for _, key in ipairs(order) do Migrate(modes[key]) end
    end
    local pos = s.point
    if type(pos) ~= "table" or not pos.point then pos = DEFAULT_POINT end
    return pos
end

function W.Place()
    if not frame then return end
    local pos = Point()
    frame:ClearAllPoints()
    frame:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
end

local function Running()
    local list, set = {}, {}
    for _, key in ipairs(order) do
        if modes[key].running() then
            list[#list + 1] = key
            set[key] = true
        end
    end
    return list, set
end

local function Other()
    local list = Running()
    for i, key in ipairs(list) do
        if key == shown then
            local nextKey = list[i % #list + 1]
            return nextKey ~= key and nextKey or nil
        end
    end
    return list[1]
end

local function DragStart()
    frame:StartMoving()
end

local function DragStop()
    frame:StopMovingOrSizing()
    local x, y = frame:GetLeft(), frame:GetTop()
    if x and y then ns.GetSettings(KEY).point = { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = x, y = y } end
    W.Place()
end

local function SetIcon(b, name, glyph)
    if UI.Textures.Apply(b.icon, name) then
        b.icon:SetVertexColor(UI.Style.Color("white"))
        b.icon:Show()
        b.glyph:Hide()
    else
        b.icon:Hide()
        b.glyph:SetText(glyph)
        b.glyph:Show()
    end
end

local function SetPauseIcon(b, paused)
    SetIcon(b, paused and "play" or "pause", paused and PLAY_GLYPH or PAUSE_GLYPH)
end

local function HeaderButton(parent, icon, glyph, onClick, tooltip)
    local b = _G.CreateFrame("Button", nil, parent)
    b:SetSize(STOP_SIZE, STOP_SIZE)
    UI.HoverWash(b)
    b.glyph = UI.Style.Text(b, "body")
    b.glyph:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ICON_SIZE, ICON_SIZE)
    b.icon:SetPoint("CENTER")
    SetIcon(b, icon, glyph)
    b:SetScript("OnClick", function(self)
        onClick()
        if self:IsMouseOver() and frame:IsShown() and modes[shown] then tooltip(self, modes[shown]) end
    end)
    b:SetScript("OnEnter", function(self)
        local mode = modes[shown]
        if mode then tooltip(self, mode) end
    end)
    b:SetScript("OnLeave", function() UI.HideTooltip() end)
    return b
end

local function Build()
    local f = _G.CreateFrame("Frame", nil, _G.UIParent)
    f:Hide()
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    P.Setup(f, { start = DragStart, stop = DragStop })
    P.Draggable(f)
    local palette = UI.Palette
    local line, soft = palette.line, palette.lineSoft
    f.fill = UI.PanelFill(f, "BACKGROUND", palette.bg, UI.WATCHER_ALPHA)
    f.fill:SetAllPoints()
    UI.Border(f, line[1], line[2], line[3], UI.EDGE_ALPHA)
    local strip = UI.PanelFill(f, "BACKGROUND", palette.panel, UI.WATCHER_ALPHA)
    strip:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    strip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    strip:SetHeight(PAD + LINE_HEIGHT - 1)
    local titleLine = UI.Solid(f, "BORDER", soft[1], soft[2], soft[3], UI.EDGE_ALPHA)
    titleLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(PAD + LINE_HEIGHT))
    titleLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -(PAD + LINE_HEIGHT))
    titleLine:SetHeight(1)

    f.header = UI.Style.Text(f, "body")
    local text2 = palette.text2
    f.header:SetTextColor(text2[1], text2[2], text2[3])
    f.header:SetPoint("LEFT", strip, "LEFT", PAD - 1, 0)

    f.stop = HeaderButton(f, "stop", "x", function()
        local mode = modes[shown]
        if mode then mode.stop() end
    end, function(self, mode) P.ActionTooltip(self, "Stop", mode.stopDetail) end)
    f.stop:SetPoint("RIGHT", strip, "RIGHT", 1 - BUTTON_GAP, 0)
    f.pause = HeaderButton(f, "pause", PAUSE_GLYPH, function()
        local mode = modes[shown]
        if mode then mode.pause() end
    end, function(self, mode)
        P.ActionTooltip(self, mode.paused() and "Resume" or "Pause", mode.pauseDetail)
    end)
    f.pause:SetPoint("RIGHT", f.stop, "LEFT", -BUTTON_GAP, 0)
    f.switch = HeaderButton(f, "switch", "<>", function()
        local other = Other()
        if other then W.Started(other) end
    end, function(self, mode)
        local other = modes[Other() or ""]
        if other then P.ActionTooltip(self, "Show " .. other.label, "The " .. mode.label .. " session keeps running.") end
    end)
    f.switch:SetPoint("RIGHT", f.pause, "LEFT", -BUTTON_GAP, 0)
    f.switch:Hide()

    f.divider = UI.Solid(f, "ARTWORK", soft[1], soft[2], soft[3], UI.EDGE_ALPHA)
    f.divider:SetHeight(1)
    f.divider:Hide()
    f.measure = UI.Style.Text(f, "body")
    f.measure:Hide()
    f.labels, f.values = labelStrings, valueStrings
    f.tipFrames, f.lineFrames = tipFrames, lineFrames
    frame = f
    W.Place()
    return f
end

local function Text(pool, i, gold)
    local fs = pool[i]
    if not fs then
        fs = gold and UI.Style.Text(frame, "body", "gold") or UI.Style.Text(frame, "body")
        fs:SetJustifyH("LEFT")
        pool[i] = fs
    end
    fs:Show()
    return fs
end

local function Anchor(fs, x, y)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
end

local function ValueWidth(fs, reserve)
    local w = UI.TextWidth(fs)
    if not reserve then return w end
    frame.measure:SetText(reserve)
    return math.max(w, UI.TextWidth(frame.measure))
end

local function HideFrom(pool, first)
    for i = first, #pool do pool[i]:Hide() end
end

local function HideUnused(pool, keep)
    for i, m in pairs(pool) do
        if not keep[i] then m:Hide() end
    end
end

local function Draw(mode, switching)
    local f = frame or Build()
    local paused = mode.paused()
    SetPauseIcon(f.pause, paused)
    f.header:SetText(mode.title() .. (paused and " (Paused)" or ""))
    P.DrawTitle(mode, f.header)
    f.switch:SetShown(switching)
    local controls = STOP_SIZE * (switching and 3 or 2) + BUTTON_GAP * (switching and 4 or 3)
    local view = mode.view()
    local summary, rows = view.summary or {}, view.rows or {}
    local labelWidth = 0
    for i, line in ipairs(summary) do
        local fs = Text(labelStrings, i, true)
        fs:SetText(line.label)
        fs:SetTextColor(UI.Style.Color(line.labelColor or "gold"))
        labelWidth = math.max(labelWidth, (line.indent and SUB_INDENT or 0) + UI.TextWidth(fs))
    end
    local valueX = PAD + labelWidth + LABEL_GAP
    local width = math.max(MIN_WIDTH, PAD + UI.TextWidth(f.header) + controls)
    local y = P.DrawBar(view.bar, CONTENT_TOP)
    local keepTips = {}
    for i, line in ipairs(summary) do
        Anchor(labelStrings[i], PAD + (line.indent and SUB_INDENT or 0), y)
        local fs = Text(valueStrings, i)
        fs:SetText(line.value)
        fs:SetTextColor(UI.Style.Color(line.color or "white"))
        fs:SetJustifyH("RIGHT")
        fs:ClearAllPoints()
        fs:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -y)
        width = math.max(width, valueX + ValueWidth(fs, line.reserve) + PAD)
        if line.tooltip then
            tipFrames[i] = tipFrames[i] or P.MouseFrame()
            tipFrames[i].lines = line.tooltip
            P.Cover(tipFrames[i], y)
            keepTips[i] = true
        end
        y = y + LINE_HEIGHT
    end
    HideUnused(tipFrames, keepTips)
    local hintWidth
    y, hintWidth = P.DrawHint(view.hint, y)
    width = math.max(width, hintWidth)
    if #rows > 0 then
        f.divider:ClearAllPoints()
        f.divider:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + DIVIDER_GAP))
        f.divider:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(y + DIVIDER_GAP))
        f.divider:Show()
        y = y + DIVIDER_GAP * 2 + 1
    else
        f.divider:Hide()
    end
    local nameWidth, columns = 0, {}
    for i, row in ipairs(rows) do
        local fs = Text(nameStrings, i)
        fs:SetText(row.name)
        nameWidth = math.max(nameWidth, UI.TextWidth(fs))
        for j, cell in ipairs(row.cells) do
            cellStrings[j] = cellStrings[j] or {}
            local c = Text(cellStrings[j], i)
            c:SetJustifyH("RIGHT")
            c:SetText(cell)
            c:SetTextColor(UI.Style.Color(row.colors and row.colors[j] or "white"))
            columns[j] = math.max(columns[j] or 0, UI.TextWidth(c))
        end
    end
    local header = #rows > 0 and view.header or nil
    for j, w in ipairs(P.HeaderWidths(header)) do columns[j] = math.max(columns[j] or 0, w) end
    local gap = header and COLUMN_GAP or 0
    local edges, x = {}, PAD + nameWidth + NAME_GAP
    for j, w in ipairs(columns) do
        x = x + (j > 1 and gap or 0) + w
        edges[j] = x
    end
    if #rows > 0 then width = math.max(width, x + PAD) end
    if header then
        local offsets = {}
        for j, edge in ipairs(edges) do offsets[j] = edge - x - PAD end
        P.DrawHeader(offsets, y)
        y = y + LINE_HEIGHT
    end
    local keepLines = {}
    for i, row in ipairs(rows) do
        Anchor(nameStrings[i], PAD, y)
        for j = 1, #row.cells do
            local c = cellStrings[j][i]
            c:ClearAllPoints()
            c:SetPoint("TOPRIGHT", f, "TOPRIGHT", edges[j] - x - PAD, -y)
        end
        if row.itemID then
            local line = lineFrames[i] or P.ItemLine()
            lineFrames[i] = line
            line.itemID, line.lines = row.itemID, row.tooltip
            P.Cover(line, y)
            keepLines[i] = true
        end
        y = y + LINE_HEIGHT
    end
    HideUnused(lineFrames, keepLines)
    HideFrom(labelStrings, #summary + 1)
    HideFrom(valueStrings, #summary + 1)
    HideFrom(nameStrings, #rows + 1)
    for j, pool in ipairs(cellStrings) do HideFrom(pool, j <= #columns and #rows + 1 or 1) end
    width = math.max(width, sticky[shown] or 0)
    sticky[shown] = width
    P.SizeBar(width)
    f:SetSize(width, y + PAD)
    f:Show()
end

function W.RegisterMode(key, mode)
    if not modes[key] then order[#order + 1] = key end
    modes[key] = mode
    Migrate(mode)
    W.Place()
end

function W.Started(key)
    if not modes[key] then return end
    shown, sticky[key] = key, nil
    W.Refresh()
end

local PAUSED_REDRAW, pausedTicks = 5, 0

local function Tick()
    local dirty = false
    for _, key in ipairs(order) do
        local mode = modes[key]
        if mode.tick and mode.running() and mode.tick() then dirty = true end
    end
    local mode = shown and modes[shown]
    pausedTicks = pausedTicks + 1
    if dirty or pausedTicks >= PAUSED_REDRAW or not (mode and mode.running() and mode.paused()) then
        pausedTicks = 0
        W.Refresh()
    end
end

local function SyncTicker(running)
    if running and not ticker then
        ticker = _G.C_Timer.NewTicker(1, Tick)
    elseif not running and ticker then
        ticker:Cancel()
        ticker = nil
    end
end

function W.Refresh()
    local running, isRunning = Running()
    for _, key in ipairs(order) do
        if not isRunning[key] then sticky[key] = nil end
    end
    SyncTicker(#running > 0)
    local before = shown
    if not (shown and isRunning[shown]) then shown = running[1] end
    if shown ~= before and shown then sticky[shown] = nil end
    if not shown then
        if frame then frame:Hide() end
        return
    end
    Draw(modes[shown], #running > 1)
end

function W.Frame()
    return frame
end

function W.Shown()
    return shown
end
