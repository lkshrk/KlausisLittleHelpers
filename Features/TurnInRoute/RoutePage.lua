local _, ns = ...
local UI = ns.UI

local RoutePage = {}
ns.RoutePage = RoutePage

local STRETCH = "UIMenuButtonStretchTemplate"
local PLAN_W, BUTTON_H = 96, 22
local BOOKS = { "books-here", "books-all" }
local SLOTS = {
    { "current", { 0, 8, 0, 4 }, "Next stop" },
    { "add", { 0, 8, 4, 2 }, "Add to route" },
    { "stops", { 8, 4, 0, 6 }, "Stops", true },
}
local PLAN_TIP = "Orders these stops from where you stand."
local BLOCKED = "Needs Questie."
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

local function CountOf(key)
    return ns.Hub.Memo("route.count." .. key, function() return { n = ns.RouteMix.Count(key) } end).n
end

local function PreviewOf(key, limit)
    return ns.Hub.Memo("route.preview." .. key, function() return { rows = ns.RouteSources.Preview(key, limit) } end).rows
end

local function Counts(lines)
    local counts = {}
    for _, line in ipairs(lines) do counts[line.key] = CountOf(line.key) end
    return counts
end

local function ReadyKeys(lines, counts)
    local keys, total = {}, 0
    local here = (counts["books-here"] or 0) > 0
    for _, line in ipairs(lines) do
        local n = counts[line.key]
        if n and n > 0 and not (line.key == "books-all" and here) then
            keys[#keys + 1] = line.key
            total = total + n
        end
    end
    return keys, total
end

local function PlanReason(keys)
    if not ns.RoutePlanner.Ready() then return BLOCKED end
    if #keys == 0 then return "Nothing ready to route." end
end

local function Message(message, _, quiet)
    if not quiet then ns.Print(message) end
    RoutePage.Update()
end

local function PlanNow()
    local lines = RoutePage.Lines()
    local keys = ReadyKeys(lines, Counts(lines))
    return keys, PlanReason(keys)
end

local function PlanTip()
    local _, reason = PlanNow()
    local tip = { { left = "Plan route", gold = true }, { left = reason or PLAN_TIP, grey = true } }
    if not reason and InCombatLockdown() then tip[3] = { left = "Runs after combat.", grey = true } end
    return tip
end

local function Plan()
    local keys, reason = PlanNow()
    if reason then return end
    ns.RoutePlanner.AddSources(keys, Message)
end

local function BandText(view, p, ready, sources, blocked)
    if view.state == "active" then
        local main = "Stop " .. (p and p.index or 1) .. " of " .. (p and p.total or #view.blocks)
        if view.paused then return main, "paused" end
        if p and p.seconds then return main, "about " .. ns.RouteStopsPanel.Minutes(p.seconds) .. " left" end
        return main, ns.RouteRows.Count(#view.blocks)
    end
    if view.state == "finished" then return "Route complete", view.message and view.message.text end
    if blocked then return "No route yet", "needs Questie" end
    if ready == 0 then return "No route yet", "nothing ready" end
    return "No route yet", UI.Plural(ready, "1 stop ready", "%d stops ready") .. " from " .. UI.Plural(sources, "1 source", "%d sources")
end

local function Previews(keys)
    local cap, list = ns.RouteMix.STOP_CAP, {}
    for _, key in ipairs(keys) do
        local room = cap - #list
        if room <= 0 then break end
        local rows = PreviewOf(key, room)
        local spec = ns.RouteSources.Get(key)
        for _, row in ipairs(rows or {}) do
            if #list >= cap then break end
            list[#list + 1] = { name = row.name, detail = row.detail, icon = row.icon or (spec and spec.stopIcon) }
        end
    end
    return list
end

local function Draw(owner)
    local RP, Call = ns.RoutePlanner, ns.Hub.Call
    local view = RP.View()
    local progress = RP.Progress()
    local active = view.state == "active"
    local lines = RoutePage.Lines()
    local counts = Counts(lines)
    local keys, ready = ReadyKeys(lines, counts)
    local blocked = not RP.Ready() and BLOCKED or nil
    owner.view = view

    owner.band:SetSummary(BandText(view, progress, ready, #keys, blocked))
    local help = "Switch sources on or off, then plan from where you stand."
    if active then
        help = view.paused and "Guidance is paused. Ctrl+click a stop to skip it." or "Click a stop to select it, or Ctrl+click to skip it."
    elseif blocked then
        help = "Planning requires Questie."
    end
    local last = not active and ns.Plain.Text(ns.RouteMix.LastMessage())
    if last and last ~= "" then
        help = "Last plan: " .. last
        owner.band:SetSummaryTip({ { left = "Last plan", gold = true }, { left = last } })
    else
        owner.band:SetSummaryTip(nil)
    end
    owner.band.help:SetText(help)
    owner.band:SetActions(active and {} or { owner.band.plan })
    owner.band.plan:SetActive(PlanReason(keys) == nil)

    local by = owner.byName
    local previews = active and {} or Previews(keys)
    if active then
        by.current:Show()
        by.add:Place(0, 8, 4, 2)
        by.stops:Place(8, 4, 0, 6)
        owner.gridTracks = UI.Grid.TRACKS
        Call(ns.RouteCurrentStop.Fill, by.current, view, progress)
    else
        by.current:Hide()
        by.add:Place(0, 12, 0, 2)
        local tracks = math.max(2, math.min(4, math.ceil((52 + #previews * 40 + 4) / 70)))
        by.stops:Place(0, 12, 2, tracks)
        owner.gridTracks = 2 + tracks
    end
    local legs = RP.LegCount()
    Call(ns.RouteSourcesPanel.Fill, by.add, { lines = lines, counts = counts, blocked = blocked, active = legs > 0, legs = legs, message = Message, redraw = RoutePage.Update })
    Call(ns.RouteStopsPanel.Fill, by.stops, {
        view = view, progress = progress, active = active, leftOut = active and ns.RouteMix.LeftOut() or 0,
        ready = ready, blocked = blocked, previews = previews, handlers = owner.handlers,
    })
    owner.stopRows, owner.stopPool = by.stops.stopRows or {}, by.stops.stopPool or {}
end

local function Build(host, width, height)
    local owner = CreateFrame("Frame", nil, host)
    page = owner
    owner:SetAllPoints(host)
    owner:SetSize(width, height)
    owner.band = UI.TitleBand(owner)
    owner.band:SetTitle("Route")
    owner.band.title:ClearAllPoints()
    owner.band.title:SetPoint("LEFT", owner.band, "LEFT", 0, 6)
    owner.band.summary:ClearAllPoints()
    owner.band.summary:SetPoint("LEFT", owner.band.title, "RIGHT", 12, -3)
    owner.band.help = UI.Style.Text(owner.band, "small", "grey")
    owner.band.help:SetPoint("BOTTOMLEFT", owner.band, "BOTTOMLEFT", 0, 0)
    owner.band.help:SetWordWrap(false)
    owner.band.help:SetWidth(650)
    owner.band.plan = UI.Style.Button(owner.band, { text = "Plan route", width = PLAN_W, height = BUTTON_H, template = STRETCH,
        tooltip = PlanTip, onClick = Plan })
    owner.band.plan:Hide()
    owner.handlers = {
        onArrow = function(leg) ns.RoutePlanner.PointAt(leg); RoutePage.Update() end,
        onSkip = function(leg) ns.RoutePlanner.SkipLeg(leg); RoutePage.Update() end,
    }
    owner.panels, owner.byName = {}, {}
    for i, s in ipairs(SLOTS) do
        local panel = UI.Panel(owner, { slot = s[2], title = s[3], scroll = s[4], footer = s[4] })
        panel.gridName = s[1]
        owner.panels[i], owner.byName[s[1]] = panel, panel
    end
    owner:SetScript("OnHide", function()
        for _, row in ipairs(owner.byName.add.sourceRows or {}) do
            if UI.IsMenuOpen(row.addTool) then UI.CloseMenus(); break end
        end
    end)
    ns.RouteStopsPanel.Tools(owner.byName.stops)
    owner.stopRows, owner.stopPool = {}, {}
    return owner
end

function RoutePage.Update()
    if not (page and page:IsVisible()) then return end
    ns.Hub.Call(ns.Hub.Pass, Draw, page)
    ns.Hub.Drawn(RoutePage.HubSection.id)
end

RoutePage.HubSection = {
    id = "route", group = "go", order = 20, title = "Route", icon = "hubRoute",
    build = Build,
    show = function(owner) Draw(owner) end,
    count = RoutePage.Count,
    refresh = function(owner) if owner then Draw(owner) end end,
}
