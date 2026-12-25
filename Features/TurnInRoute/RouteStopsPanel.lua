local _, ns = ...
local UI = ns.UI
local Plain = ns.Plain

local Stops = {}
ns.RouteStopsPanel = Stops

local TOOL = 16
local DEFAULT_ICON = "questActive"
local PLANNED, NOT_PLANNED = "Plan route puts these in order.", "Not planned yet."
local NOTHING, NOTHING_FOOT = "Nothing to route yet.", "Switch on a source or finish a quest."
local SKIP_HINT = "Right-click a stop to skip it."

function Stops.Minutes(seconds)
    return UI.Minutes(math.max(1, math.ceil(seconds / 60)))
end

local function Tool(panel, key, icon, tip, act)
    local b = UI.IconButton(panel.header, {
        icon = icon, size = TOOL, dot = true, idleAlpha = UI.IDLE_ALPHA,
        tooltip = function() return tip(panel) end,
        onClick = function() if panel.routeActive then act() end end,
    })
    b:Hide()
    panel:AddTool(key, b)
    return b
end

function Stops.Tools(panel)
    if panel.stopTool then return end
    local RR = ns.RouteRows
    panel.stopTool = Tool(panel, "stop", "stopSquare", function()
            return RR.ActionTip("Stop the route", UI.Plural(ns.RoutePlanner.LegCount(), "Removes its 1 stop. Asks first.", "Removes its %d stops. Asks first."))
        end,
        function() ns.RoutePlanner.ConfirmStop() end)
    panel.refreshTool = Tool(panel, "refresh", "refresh", function(p) return RR.ActionTip("Refresh", p.refreshTip or "") end,
        function()
            ns.RoutePlanner.RefreshRoute()
            ns.RoutePage.Update()
        end)
end

local function Detail(zone, n)
    local quests = UI.Plural(n, "1 quest", "%d quests")
    return (zone and zone ~= "") and (zone .. UI.Style.SEP .. quests) or quests
end

local function TimeOf(leg)
    local t = Plain.Number(leg.time)
    if t and t >= 0 then return Stops.Minutes(t) end
end

local function Number(block)
    return Plain.Number(block.leg.number) or 0
end

local function Merge(view)
    local done, open, list = view.doneBlocks or {}, view.blocks or {}, {}
    local a, b = 1, 1
    while a <= #done or b <= #open do
        local d, o = done[a], open[b]
        if d and (not o or Number(d) <= Number(o)) then
            list[#list + 1], a = d, a + 1
        else
            list[#list + 1], b = o, b + 1
        end
    end
    return list
end

local function Pooled(panel, i, handlers)
    local row = panel.stopPool[i]
    if not row then
        row = ns.RouteStopRow(panel:Body(), handlers)
        panel.stopPool[i] = row
    end
    return row
end

local function Mixed(list)
    local first
    for _, block in ipairs(list) do
        for _, key in ipairs(block.leg.stop.sourceKeys or {}) do
            if first and key ~= first then return true end
            first = key
        end
    end
    return false
end

local function LegRow(row, block, view, mixed)
    local leg, stop = block.leg, block.stop
    local detail = Detail(stop.zone, #(leg.stop.questIds or {}))
    local tip
    if block.done then
        tip = { { left = stop.name, gold = true }, { left = detail }, { left = "Done.", grey = true } }
    else
        tip = function()
            local lines = ns.RouteRows.Tooltip(leg, view)
            lines[1].gold = true
            lines[2].left = detail
            return lines
        end
    end
    row:Set({
        number = stop.number, done = block.done, icon = mixed and stop.icon or nil, title = stop.name, detail = detail,
        value = TimeOf(leg), selected = block.current == true, leg = leg, tooltip = tip,
    })
end

local function PreviewRow(row, p, mixed)
    row:Set({
        preview = true, icon = mixed and (p.icon or DEFAULT_ICON) or nil, title = p.name, detail = p.detail,
        tooltip = { { left = p.name, gold = true }, { left = p.detail or "" }, { left = NOT_PLANNED, grey = true } },
    })
end

local function Footer(panel, ctx, p)
    local SEP = UI.Style.SEP
    if ctx.leftOut > 0 then
        panel:SetFooter(ns.RouteMix.STOP_CAP .. "-stop limit" .. SEP .. UI.Plural(ctx.leftOut, "1 stop left out", "%d stops left out"), "warn")
        return
    end
    local parts = {}
    if (p.flights or 0) > 0 then parts[#parts + 1] = UI.Plural(p.flights, "1 flight", "%d flights") end
    if (p.boats or 0) > 0 then parts[#parts + 1] = UI.Plural(p.boats, "1 boat", "%d boats") end
    panel:SetFooter(#parts > 0 and table.concat(parts, SEP) or SKIP_HINT)
end

local function PlanFooter(panel, ctx)
    local cap = ns.RouteMix.STOP_CAP
    if ctx.blocked then
        panel:SetFooter(ctx.blocked)
    elseif ctx.ready > cap then
        panel:SetFooter(cap .. "-stop limit" .. UI.Style.SEP .. (ctx.ready - cap) .. " will be left out", "warn")
    else
        panel:SetFooter(ctx.ready > 0 and PLANNED or NOTHING_FOOT)
    end
end

function Stops.Fill(panel, ctx)
    Stops.Tools(panel)
    panel.stopPool = panel.stopPool or {}
    panel.routeActive = ctx.active
    panel.refreshTip = ctx.view.refreshTip
    panel:ShowTool("stop", ctx.active)
    panel:ShowTool("refresh", ctx.active)
    panel:SetTitle("Stops")
    local rows = {}
    if ctx.active then
        local p = ctx.progress or {}
        local list = Merge(ctx.view)
        local done = p.done or #(ctx.view.doneBlocks or {})
        local mixed = Mixed(list)
        panel:SetCount(tostring(p.total or #list))
        panel:SetNote(done > 0 and (UI.FormatNumber(done) .. " done") or nil)
        for i, block in ipairs(list) do
            rows[i] = Pooled(panel, i, ctx.handlers)
            LegRow(rows[i], block, ctx.view, mixed)
        end
        Footer(panel, ctx, p)
    else
        for i, p in ipairs(ctx.previews) do
            rows[i] = Pooled(panel, i, ctx.handlers)
            PreviewRow(rows[i], p, ctx.previewMixed)
        end
        panel:SetCount(ctx.ready > 0 and (ctx.ready .. " ready") or nil)
        panel:SetNote(ctx.ready > 0 and "not planned yet" or nil)
        PlanFooter(panel, ctx)
    end
    panel.stopRows = rows
    panel:Stack(rows)
    local empty = #rows == 0
    panel:SetEmpty(empty and { icon = "hubRoute", heading = ctx.ready > 0 and UI.Plural(ctx.ready, "1 stop ready.", "%d stops ready.") or NOTHING } or nil)
    return rows
end
