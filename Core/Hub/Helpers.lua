local _, ns = ...
local UI = ns.UI

local Helpers = {}
ns.HubHelpers = Helpers

local GROUPS = {
    { id = "helpers", label = "Helpers" },
    { id = "qol", label = "QoL" },
    { id = "thirdparty", label = "3rd Party" },
}
local ROW_H, BUTTON_W, GEAR, STATE_W = 36, 64, 20, 110
local STRETCH = "UIMenuButtonStretchTemplate"
local EMPTY = "No helpers to show."

local function Group(spec)
    for _, g in ipairs(GROUPS) do
        if g.id == spec.tab then return g.id end
    end
    return "helpers"
end

local function OpenFor(spec, hub, helper)
    if helper and helper.open then return function() ns.Hub.Call(helper.open) end end
    if hub.section then return function() ns.Hub.Open(hub.section.id) end end
    local launcher = spec.launcher
    if launcher and not (helper and helper.toggle) then return function() ns.Hub.Call(launcher.onClick) end end
end

local function Settings(spec)
    return function() ns.OpenFeatureOptions(spec.key) end
end

local function MakeRow(e)
    local spec, hub = e.spec, e.hub
    local helper = hub.helper or nil
    local row = { key = e.key, title = spec.title or e.key, description = spec.description }
    local missing = ns.MissingAddons(spec, ns.AddonLoaded)
    if #missing > 0 then
        row.state, row.stateColor = ns.RequiresText(missing, ns.AddonTitle), "grey"
        return row
    end
    if not ns.IsRunning(e.key) then
        row.state, row.stateColor = "Off", "grey"
        row.settings = Settings(spec)
        return row
    end
    if ns.EnableFailed(e.key) then
        if spec.options then row.settings = Settings(spec) end
        return row
    end
    if helper and helper.state then
        local good, text, color = ns.Hub.Call(helper.state)
        if good and type(text) == "string" then row.state, row.stateColor = text, color end
    end
    if helper and helper.toggle then
        local _, on = ns.Hub.Call(helper.running)
        row.toggleLabel = on and "Stop" or "Start"
        row.toggle = function()
            ns.Hub.Call(helper.toggle)
            ns.Hub.Refresh()
        end
    end
    row.open = OpenFor(spec, hub, helper)
    if spec.options then row.settings = Settings(spec) end
    return row
end

function Helpers.Groups()
    local byId = {}
    for _, g in ipairs(GROUPS) do byId[g.id] = { id = g.id, label = g.label, rows = {} } end
    for _, e in ipairs(ns.Hub.Entries()) do
        if e.hub.helper ~= false then
            local rows = byId[Group(e.spec)].rows
            rows[#rows + 1] = MakeRow(e)
        end
    end
    local out = {}
    for _, g in ipairs(GROUPS) do
        if #byId[g.id].rows > 0 then out[#out + 1] = byId[g.id] end
    end
    return out
end

local function Retire(frame)
    if GameTooltip:IsOwned(frame) then UI.HideTooltip() end
end

local function Slots()
    local L = UI.Layout
    local gear = L.LABEL_X
    local open = gear + GEAR + L.ROW_GAP
    local start = open + BUTTON_W + L.ROW_GAP
    local state = start + BUTTON_W + L.ROW_GAP
    return { gear = gear, open = open, start = start, state = state, text = state + STATE_W + L.ROW_GAP }
end

local function ActionButton(row, verb)
    return UI.Style.Button(row, { text = verb, width = BUTTON_W, template = STRETCH,
        tooltip = function(self)
            return { { left = self:GetText() or verb, gold = true }, { left = row.data.title, grey = true } }
        end,
        onClick = function() row.data[verb == "Open" and "open" or "toggle"]() end })
end

local function RowTip(row)
    local d = row.data
    local lines = { { left = d.title, gold = true } }
    if d.description and d.description ~= "" then lines[#lines + 1] = { left = d.description } end
    if d.state and (UI.IsCut(row.state) or #lines == 1) then
        lines[#lines + 1] = d.description and { left = d.state, grey = true } or { left = d.state }
    end
    if #lines > 1 then return lines end
end

local function SyncWash(row)
    row.hl:SetShown(row:IsMouseOver() and true or false)
end

local function NewRow(page)
    return function(parent)
        local slots = Slots()
        local row = CreateFrame("Frame", nil, parent)
        page.rows[#page.rows + 1] = row
        row:SetHeight(ROW_H)
        row:EnableMouse(true)
        row.hl = UI.HoverWash(row, { manual = true })
        row.title = UI.Style.Text(row, "body")
        row.title:SetWordWrap(false)
        row.title:SetPoint("TOPLEFT", row, "TOPLEFT", UI.Layout.LABEL_X, -UI.Layout.ROW_GAP)
        row.desc = UI.Style.Text(row, "small", "grey")
        row.desc:SetWordWrap(false)
        row.desc:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, 0)
        row.state = UI.Style.Text(row, "small")
        row.state:SetWordWrap(false)
        row.state:SetJustifyH("RIGHT")
        row.state:SetWidth(STATE_W)
        row.state:SetPoint("RIGHT", row, "RIGHT", -slots.state, 0)
        row.startButton = ActionButton(row, "Start")
        row.startButton:SetPoint("RIGHT", row, "RIGHT", -slots.start, 0)
        row.openButton = ActionButton(row, "Open")
        row.openButton:SetPoint("RIGHT", row, "RIGHT", -slots.open, 0)
        row.gear = UI.SettingsButton(row, GEAR, function() row.data.settings() end, function()
            return { { left = "Settings", gold = true }, { left = row.data.title, grey = true } }
        end)
        row.gear:SetPoint("RIGHT", row, "RIGHT", -slots.gear, 0)
        row:SetScript("OnEnter", function(self)
            self.hl:Show()
            local lines = RowTip(self)
            if lines then UI.ShowLinesTooltip(self, lines) end
        end)
        row:SetScript("OnLeave", function(self)
            SyncWash(self)
            Retire(self)
        end)
        row:SetScript("OnHide", function(self)
            self.hl:Hide()
            Retire(self)
        end)
        for _, child in ipairs({ row.startButton, row.openButton, row.gear }) do
            child:HookScript("OnEnter", function() row.hl:Show() end)
            child:HookScript("OnLeave", function() SyncWash(row) end)
        end
        return row
    end
end

local function ReshowHovered(area, rows)
    if not area:IsMouseOver() then return end
    for _, row in ipairs(rows) do
        if UI.IsMouseFocus(row) then return row:GetScript("OnEnter")(row) end
        if UI.IsMouseFocus(row, true) then return row.hl:Show() end
    end
end

local function Fill(row, data, width)
    Retire(row)
    row.data = data
    row.hl:Hide()
    row:SetWidth(width)
    row.title:SetText(data.title)
    row.title:SetWidth(math.max(0, width - UI.Layout.LABEL_X - Slots().text))
    row.desc:SetText(data.description or "")
    row.desc:SetWidth(row.title:GetWidth())
    row.state:SetText(data.state or "")
    row.state:SetTextColor(UI.Style.Color(data.stateColor or "white"))
    if data.toggle then row.startButton:SetText(data.toggleLabel) end
    row.startButton:SetShown(data.toggle ~= nil)
    row.openButton:SetShown(data.open ~= nil)
    row.gear:SetShown(data.settings ~= nil)
end

local function Draw(page)
    local L = UI.Layout
    local area = page.area
    local groups = Helpers.Groups()
    local offset = area:GetScroll()
    area:ReleaseAll()
    page.view = { headers = {}, rows = {} }
    if #groups == 0 then
        area:Hide()
        page.empty:Set({ heading = EMPTY })
        page.empty:Show()
        return
    end
    page.empty:Hide()
    area:Show()
    local width = area:ContentWidth()
    if width <= 0 then width = page:GetWidth() - 2 * L.PAD - area.gutter end
    local y = 0

    local function Place(frame, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", area.content, "TOPLEFT", 0, -y)
        y = y + height
    end

    for _, g in ipairs(groups) do
        if y > 0 then y = y + L.GROUP_GAP end
        local h = area:Acquire("header", page.newHeader)
        h:SetWidth(width)
        h:Set(g.id, g.label, #g.rows, false)
        h:SetLocked(true)
        h:SetStatus(nil)
        page.view.headers[#page.view.headers + 1] = h
        Place(h, h:GetHeight())
        for _, data in ipairs(g.rows) do
            y = y + L.ROW_GAP
            local row = area:Acquire("row", page.newRow)
            Fill(row, data, width)
            page.view.rows[#page.view.rows + 1] = row
            Place(row, ROW_H)
        end
    end
    area:SetContentHeight(y + L.BOTTOM)
    area:SetScroll(offset)
    ReshowHovered(area, page.view.rows)
end

local function Build(host, width, height)
    local L = UI.Layout
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.headers, page.rows, page.view = {}, {}, { headers = {}, rows = {} }
    page.newRow = NewRow(page)
    page.newHeader = function(parent)
        local h = UI.ZoneHeader(parent)
        page.headers[#page.headers + 1] = h
        return h
    end
    page.head = CreateFrame("Frame", nil, page)
    page.head:SetPoint("TOPLEFT", page, "TOPLEFT", L.PAD, -L.PAD)
    page.head:SetPoint("TOPRIGHT", page, "TOPRIGHT", -L.PAD, -L.PAD)
    page.head:SetHeight(L.HEADER_H)
    page.title = UI.Style.Text(page.head, "heading")
    page.title:SetPoint("LEFT", page.head, "LEFT", 0, 0)
    page.title:SetText("Helpers")
    page.rule = page:CreateTexture(nil, "ARTWORK")
    page.rule:SetHeight(1)
    page.rule:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT", 0, 0)
    page.rule:SetPoint("TOPRIGHT", page.head, "BOTTOMRIGHT", 0, 0)
    UI.PaintRule(page.rule)
    UI.OnLooksChanged(function() UI.PaintRule(page.rule) end)
    page.area = UI.ScrollArea(page)
    page.area:SetPoint("TOPLEFT", page.rule, "BOTTOMLEFT", 0, -L.ROW_GAP)
    page.area:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -L.PAD, L.BOTTOM)
    page.empty = UI.EmptyState(page)
    page.empty:SetPoint("CENTER", page.area, "CENTER", 0, 0)
    return page
end

Helpers.SECTION = {
    id = "helpers", group = "tools", order = 90, title = "Helpers",
    build = Build,
    show = Draw,
    refresh = Draw,
}

ns.Hub.RegisterSection(Helpers.SECTION, nil)
