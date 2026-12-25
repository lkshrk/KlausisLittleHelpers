local _, ns = ...
local UI = ns.UI

local Helpers = {}
ns.HubHelpers = Helpers

local ROW_H, BUTTON_W = 62, 80
local STRETCH = "UIMenuButtonStretchTemplate"
local EMPTY = "No trackers available."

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
        return row
    end
    if ns.EnableFailed(e.key) then
        row.state = "Unavailable"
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
    return row
end

function Helpers.Groups()
    local rows = {}
    for _, e in ipairs(ns.Hub.Entries()) do
        if (e.key == "FarmTracker" or e.key == "RepTracker") and e.hub.helper and e.hub.helper.toggle then
            local row = MakeRow(e)
            row.description = e.key == "RepTracker" and "Reputation gains and turn-ins" or "Loot and gold"
            local running = e.hub.running
            if running and ns.IsRunning(e.key) and not ns.EnableFailed(e.key) then
                local good, entry = ns.Hub.Call(running)
                entry = good and ns.HubContract.Entry(entry)
                if entry then
                    local parts = {}
                    for _, key in ipairs({ "text", "detail" }) do
                        if entry[key] and entry[key] ~= "" then parts[#parts + 1] = entry[key] end
                    end
                    row.description = table.concat(parts, UI.Style.SEP)
                end
            end
            if e.key == "RepTracker" then
                local handIn = row.toggleLabel == "Stop" and ns.RepTracker and ns.RepTracker.HandInText()
                if handIn then row.description = row.description .. UI.Style.SEP .. handIn end
                if row.toggleLabel == "Start" and ns.RepTracker then row.choose = ns.RepTracker.MenuItems end
            end
            rows[#rows + 1] = row
        end
    end
    return #rows > 0 and { { id = "helpers", label = "Sessions", rows = rows } } or {}
end

local function Retire(frame)
    if GameTooltip:IsOwned(frame) then UI.HideTooltip() end
end

local function ActionButton(row, verb)
    return UI.Style.Button(row, { text = verb, width = BUTTON_W, template = STRETCH,
        tooltip = function(self)
            return { { left = self:GetText() or verb, gold = true }, { left = row.data.title, grey = true } }
        end,
        onClick = function(self)
            local d = row.data
            if verb == "Start" and d.choose then UI.DropdownMenu(self, d.choose())
            elseif d.toggle then d.toggle() end
        end })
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

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(ROW_H)
    row:EnableMouse(true)
    row.hl = UI.HoverWash(row, { manual = true })
    row.title = UI.Style.Text(row, "body")
    row.title:SetWordWrap(false)
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", UI.Layout.LABEL_X, -UI.Layout.ROW_GAP)
    row.desc = UI.Style.Text(row, "small", "grey")
    row.desc:SetWordWrap(false)
    row.desc:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -4)
    row.state = UI.Style.Text(row, "small")
    row.state:SetWordWrap(false)
    row.state:SetJustifyH("RIGHT")
    row.state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -UI.Layout.LABEL_X, -UI.Layout.ROW_GAP)
    row.startButton = ActionButton(row, "Start")
    row.startButton:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -UI.Layout.LABEL_X, 6)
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
    row.startButton:HookScript("OnEnter", function() row.hl:Show() end)
    row.startButton:HookScript("OnLeave", function() SyncWash(row) end)

    function row:SetRowWidth(width)
        self:SetWidth(width)
        self.title:SetWidth(width - 2 * UI.Layout.LABEL_X - 100)
        self.state:SetWidth(96)
        self.desc:SetWidth(width - 2 * UI.Layout.LABEL_X - (self.data.toggle and BUTTON_W + UI.Layout.ROW_GAP or 0))
    end
    return row
end

local function ReshowHovered(rows)
    for _, row in ipairs(rows) do
        if UI.IsMouseFocus(row) then return row:GetScript("OnEnter")(row) end
        if UI.IsMouseFocus(row, true) then return row.hl:Show() end
    end
end

local function Fill(row, data)
    Retire(row)
    row.data = data
    row.hl:Hide()
    row.title:SetText(data.title)
    row.desc:SetText(data.description or "")
    row.state:SetText(data.state or "")
    row.state:SetTextColor(UI.Style.Color(data.stateColor or "white"))
    if data.toggle then row.startButton:SetText(data.toggleLabel) end
    row.startButton:SetShown(data.toggle ~= nil)
end

local function Draw(page)
    local group = Helpers.Groups()[1]
    local rows, running, kinds = {}, 0, "farming"
    for i, data in ipairs(group and group.rows or {}) do
        local row = page.pool[i] or NewRow(page.panel:Body())
        page.pool[i], rows[i] = row, row
        Fill(row, data)
        if data.key == "RepTracker" then kinds = "reputation or farming" end
        if data.toggleLabel == "Stop" then running = running + 1 end
    end
    page.rows = rows
    page.panel:SetEmpty(#rows == 0 and { heading = EMPTY } or nil)
    page.panel:SetCount(#rows > 0 and tostring(#rows) or "")
    page.panel:SetFooter(#rows > 0 and ("Start a " .. kinds .. " session to track your gains. Fishing starts automatically.") or "")
    page.panel:Stack(rows, { columns = 2 })
    page.band:SetSummary(running > 0 and (running .. " of " .. #rows .. " running") or "Nothing running")
    ReshowHovered(rows)
end

local function Build(host, width, height)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.pool, page.rows = {}, {}
    page.band = UI.TitleBand(page)
    page.band:SetTitle("Tracking")
    page.panel = UI.Panel(page, { slot = { 0, UI.Grid.COLS, 0, UI.Grid.TRACKS }, title = "Sessions", footer = true })
    page:SetScript("OnHide", function() UI.CloseMenus() end)
    return page
end

Helpers.SECTION = {
    id = "helpers", group = "quests", order = 40, title = "Tracking", icon = "hubTracking", settingsPage = "tracking",
    build = Build,
    show = Draw,
    refresh = Draw,
}

ns.Hub.RegisterSection(Helpers.SECTION, nil)
