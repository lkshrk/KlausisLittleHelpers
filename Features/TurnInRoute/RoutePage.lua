local _, ns = ...
local UI = ns.UI

local RoutePage = {}
ns.RoutePage = RoutePage

local STRETCH = "UIMenuButtonStretchTemplate"
local SIDE_W, ADD_W, COUNT_W, CHECK, BUTTON_H = 300, 56, 40, 16, 22
local BOOKS = { "books-here", "books-all" }
local NO_ROUTE = "No route yet."
local page

function RoutePage.Lines()
    local Src, lines = ns.RouteSources, {}
    for _, source in ipairs(Src.List()) do lines[#lines + 1] = { key = source.key, title = source.title } end
    for _, key in ipairs(BOOKS) do
        local source = Src.Get(key)
        if source then lines[#lines + 1] = { key = key, title = source.title } end
    end
    return lines
end

function RoutePage.Count()
    local n = ns.RoutePlanner.LegCount()
    if n > 0 then return UI.Plural(n, "1 stop", "%d stops") end
end

local function AddReason(line)
    if not line.enabled then return "Switched off. Use the check to switch it on." end
    if line.amount == nil then return "Not loaded yet." end
    if line.amount == 0 then return line.hint or "Nothing to add." end
end

local function AddTip(line)
    local reason = AddReason(line)
    local tip = { { left = "Add " .. line.name, gold = true }, { left = reason or "Plans its stops into this route.", grey = true } }
    if not reason and InCombatLockdown() then tip[3] = { left = "Runs after combat.", grey = true } end
    return tip
end

local function CheckTip(line)
    local tip = {
        { left = (line.enabled and "Switch off " or "Switch on ") .. line.name, gold = true },
        { left = line.enabled and "Included in plans." or "Switched off.", grey = true },
    }
    if line.inRoute then tip[3] = { left = "Its stops stay until you refresh.", grey = true } end
    return tip
end

local function InRoute(view, key)
    for _, block in ipairs(view.blocks) do
        for _, k in ipairs(block.leg.stop.sourceKeys or {}) do
            if k == key then return true end
        end
    end
    return false
end

local function Message(message, _, quiet)
    if not quiet then ns.Print(message) end
    RoutePage.Update()
end

local function NewLine(owner, index)
    local Lay = UI.Layout
    local content = owner.sideList.content
    local line = CreateFrame("Frame", nil, content)
    line:SetHeight(Lay.HEADER_H)
    line.check = UI.IconButton(line, { icon = "checkmark", size = CHECK, iconSize = CHECK, dot = true,
        tooltip = function() return CheckTip(line) end,
        onClick = function()
            ns.RouteMix.SetEnabled(line.key, not line.enabled)
            RoutePage.Update()
        end })
    line.check:SetPoint("LEFT", line, "LEFT", Lay.LABEL_X, 0)
    line.add = UI.Style.Button(line, { text = "Add", width = ADD_W, height = BUTTON_H, template = STRETCH,
        tooltip = function() return AddTip(line) end,
        onClick = function()
            if AddReason(line) then return end
            ns.RoutePlanner.AddSources({ line.key }, Message)
        end })
    line.add:SetPoint("RIGHT", line, "RIGHT", -Lay.LABEL_X, 0)
    line.countHit = CreateFrame("Frame", nil, line)
    line.countHit:SetSize(COUNT_W, Lay.HEADER_H)
    line.countHit:SetPoint("RIGHT", line.add, "LEFT", -Lay.ROW_GAP, 0)
    line.countHit:EnableMouse(true)
    line.countText = UI.Style.Text(line.countHit, "small", "grey")
    line.countText:SetPoint("RIGHT", line.countHit, "RIGHT", 0, 0)
    line.countText:SetJustifyH("RIGHT")
    line.countHit:SetScript("OnEnter", function(self)
        if line.amount then return end
        UI.ShowLinesTooltip(self, { { left = line.name, gold = true },
            { left = line.enabled and "Not loaded yet." or "Switched off." } })
    end)
    line.countHit:SetScript("OnLeave", function() UI.HideTooltip() end)
    line.title = UI.Style.Text(line, "body", "white")
    line.title:SetPoint("LEFT", line.check, "RIGHT", Lay.ROW_GAP, 0)
    line.title:SetWordWrap(false)
    line.title:SetJustifyH("LEFT")
    line.title:SetWidth(SIDE_W - owner.sideList.gutter - 2 * Lay.LABEL_X - CHECK - ADD_W - COUNT_W - 3 * Lay.ROW_GAP)
    line.titleHit = CreateFrame("Frame", nil, line)
    line.titleHit:SetPoint("TOPLEFT", line.title, "TOPLEFT", 0, 0)
    line.titleHit:SetPoint("BOTTOMRIGHT", line.title, "BOTTOMRIGHT", 0, 0)
    line.titleHit:EnableMouse(true)
    line.titleHit:SetScript("OnEnter", function(self)
        if UI.IsCut(line.title) then UI.ShowTooltip(self, line.name) end
    end)
    line.titleHit:SetScript("OnLeave", function() UI.HideTooltip() end)
    line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * (Lay.HEADER_H + Lay.ROW_GAP)))
    line:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -((index - 1) * (Lay.HEADER_H + Lay.ROW_GAP)))
    return line
end

local function Sources(owner, view)
    local Lay = UI.Layout
    local lines = RoutePage.Lines()
    owner.lines = owner.lines or {}
    for i, source in ipairs(lines) do
        local line = owner.lines[i] or NewLine(owner, i)
        owner.lines[i] = line
        local enabled = ns.RouteMix.Enabled(source.key)
        local count = ns.RouteMix.Count(source.key)
        line.key, line.name, line.enabled, line.amount = source.key, source.title, enabled, count
        local spec = ns.RouteSources.Get(source.key)
        local shown, hint = false, nil
        if spec and spec.hint then shown, hint = ns.RouteMix.Guard(spec.hint) end
        line.hint = shown and hint or nil
        line.inRoute = InRoute(view, source.key)
        line.title:SetText(source.title)
        line.title:SetAlpha(enabled and 1 or UI.IDLE_ALPHA)
        line.countText:SetText(count and tostring(count) or (enabled and "-" or "off"))
        line.countText:SetAlpha(enabled and 1 or UI.IDLE_ALPHA)
        line.check.idleAlpha = (not enabled) and UI.IDLE_ALPHA or nil
        line.check:SetActive(true)
        line.add:SetActive(AddReason(line) == nil)
        line:Show()
    end
    for i = #lines + 1, #owner.lines do owner.lines[i]:Hide() end
    owner.sideList:SetContentHeight(#lines * (Lay.HEADER_H + Lay.ROW_GAP))
end

local function Rows(owner, view)
    local Lay, list = UI.Layout, owner.list
    list:ReleaseAll()
    owner.view = { rows = {} }
    local y = 0
    local width = list:ContentWidth()
    if width <= 0 then width = owner.listWidth - list.gutter end
    for i, block in ipairs(view.blocks) do
        if i > 1 then y = y + Lay.ROW_GAP end
        local row = list:Acquire("row", owner.newRow)
        row:SetRowWidth(width)
        row:Update(block, view)
        row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -y)
        owner.view.rows[i] = row
        y = y + row:GetHeight()
    end
    list:SetContentHeight(y + Lay.BOTTOM)
end

local function Header(owner, view, active)
    local out = active and ns.RouteMix.LeftOut() or 0
    owner.summary:SetText(active and ns.RouteRows.Count(#view.blocks) or "")
    owner.leftOut:SetText(out > 0 and (" - " .. out .. " left out") or "")
    owner.stop:SetActive(active)
    owner.refresh:SetActive(active)
    owner.refreshTip = active and view.refreshTip or nil
end

local function Render(owner)
    local view = ns.RoutePlanner.View()
    local active = view.state == "active"
    Header(owner, view, active)
    owner.list:SetShown(active)
    if active then
        Rows(owner, view)
        owner.empty:Hide()
        owner.note:Hide()
    else
        owner.list:ReleaseAll()
        owner.view = { rows = {} }
        local finished = view.state == "finished"
        owner.empty:Set({ heading = finished and view.message.title or NO_ROUTE })
        owner.empty:Show()
        local note = finished and view.message.text or ns.RouteMix.LastMessage()
        owner.note:SetText(note or "")
        owner.note:SetShown(note ~= nil)
    end
    Sources(owner, view)
end

local function Button(owner, text, width, tip, onClick)
    local b = UI.Style.Button(owner.head, { text = text, width = width, height = BUTTON_H, template = STRETCH, tooltip = tip, onClick = onClick })
    return b
end

local function Build(host, width, height)
    local Lay = UI.Layout
    local owner = CreateFrame("Frame", nil, host)
    page = owner
    owner:SetAllPoints(host)
    owner:SetSize(width, height)
    owner.view = { rows = {} }
    owner.listWidth = width - 3 * Lay.PAD - SIDE_W
    owner.head = CreateFrame("Frame", nil, owner)
    owner.head:SetPoint("TOPLEFT", owner, "TOPLEFT", Lay.PAD, -Lay.PAD)
    owner.head:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -Lay.PAD, -Lay.PAD)
    owner.head:SetHeight(Lay.HEADER_H)
    owner.title = UI.Style.Text(owner.head, "heading")
    owner.title:SetPoint("LEFT", owner.head, "LEFT", 0, 0)
    owner.title:SetText("Route")
    owner.summary = UI.Style.Text(owner.head, "small", "white")
    owner.summary:SetPoint("LEFT", owner.title, "RIGHT", Lay.GROUP_GAP, 0)
    owner.leftOut = UI.Style.Text(owner.head, "small", "grey")
    owner.leftOut:SetPoint("LEFT", owner.summary, "RIGHT", 0, 0)
    owner.stop = Button(owner, "Stop", 56, function()
        return ns.RouteRows.ActionTip("Stop the route", owner.stop:IsEnabled() and ns.RouteRows.STOP_TIP or "No route to stop.")
    end, function() ns.RoutePlanner.Abort() end)
    owner.stop:SetPoint("RIGHT", owner.head, "RIGHT", 0, 0)
    owner.refresh = Button(owner, "Refresh", 72, function()
        return ns.RouteRows.ActionTip("Refresh", owner.refreshTip or "No route to refresh.")
    end, function() ns.RoutePlanner.RefreshRoute() end)
    owner.refresh:SetPoint("RIGHT", owner.stop, "LEFT", -Lay.ROW_GAP, 0)
    owner.rule = owner:CreateTexture(nil, "ARTWORK")
    owner.rule:SetHeight(1)
    owner.rule:SetPoint("TOPLEFT", owner.head, "BOTTOMLEFT", 0, 0)
    owner.rule:SetPoint("TOPRIGHT", owner.head, "BOTTOMRIGHT", 0, 0)
    UI.PaintRule(owner.rule)
    local handlers = {
        onArrow = function(leg) ns.RoutePlanner.PointAt(leg) end,
        onSkip = function(leg) ns.RoutePlanner.SkipLeg(leg) end,
    }
    owner.newRow = function(parent) return ns.RouteStopRow(parent, handlers) end
    owner.list = UI.ScrollArea(owner)
    owner.list:SetPoint("TOPLEFT", owner.rule, "BOTTOMLEFT", 0, -Lay.ROW_GAP)
    owner.list:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", Lay.PAD, Lay.BOTTOM)
    owner.list:SetWidth(owner.listWidth)
    owner.side = CreateFrame("Frame", nil, owner)
    owner.side:SetPoint("TOPRIGHT", owner.rule, "BOTTOMRIGHT", 0, -Lay.ROW_GAP)
    owner.side:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -Lay.PAD, Lay.BOTTOM)
    owner.side:SetWidth(SIDE_W)
    owner.sideHeader = UI.ZoneHeader(owner.side)
    owner.sideHeader:SetPoint("TOPLEFT", owner.side, "TOPLEFT", 0, 0)
    owner.sideHeader:SetWidth(SIDE_W)
    owner.sideHeader:Set("add", "Add to this route")
    owner.sideHeader:SetLocked(true)
    owner.sideList = UI.ScrollArea(owner.side)
    owner.sideList:SetPoint("TOPLEFT", owner.side, "TOPLEFT", 0, -(Lay.HEADER_H + Lay.ROW_GAP))
    owner.sideList:SetPoint("BOTTOMRIGHT", owner.side, "BOTTOMRIGHT", 0, 0)
    owner.empty = UI.EmptyState(owner)
    owner.empty:SetPoint("CENTER", owner.list, "CENTER", 0, 0)
    owner.note = UI.Style.Text(owner, "small", "grey")
    owner.note:SetWidth(owner.listWidth)
    owner.note:SetJustifyH("CENTER")
    owner.note:SetPoint("TOP", owner.empty, "BOTTOM", 0, -Lay.ROW_GAP)
    owner.note:Hide()
    UI.OnLooksChanged(function()
        UI.PaintRule(owner.rule)
        if owner:IsVisible() then Render(owner) end
    end)
    return owner
end

function RoutePage.Update()
    if page and page:IsVisible() then Render(page) end
end

RoutePage.HubSection = {
    id = "route", group = "go", order = 20, title = "Route",
    build = Build,
    show = function(owner) Render(owner) end,
    count = RoutePage.Count,
    refresh = function() RoutePage.Update() end,
}
