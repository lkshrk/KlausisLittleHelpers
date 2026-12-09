local _, ns = ...
local UI = ns.UI

local Sources = {}
ns.RouteSourcesPanel = Sources

local ROW, TOOL = 26, 16
local DEFAULT_ICON = "questActive"
local SHORT = {
    ["books-here"] = { title = "Books here", scope = "On this continent." },
    ["books-all"] = { title = "All books", scope = "On every continent." },
}

local function Free(ctx)
    return math.max(ns.RouteMix.STOP_CAP - ctx.legs, 0)
end

local function Reason(row)
    local s = row.src
    if not s.enabled then return "Switched off." end
    if s.ctx.blocked then return s.ctx.blocked end
    if s.count == nil then return "Not loaded yet." end
    if s.count == 0 then
        if s.held then return "Every stop is already in the route." end
        local spec = ns.RouteSources.Get(s.key)
        local shown, hint
        if spec and spec.hint then shown, hint = ns.RouteMix.Guard(spec.hint) end
        return shown and hint or "Nothing new to add."
    end
end

local function FactionPicker(row)
    local s, R = row.src, ns.RepFinder
    return s and s.key == "repgivers" and R and R.RouteFactions and R.AddFactionToRoute and R.RemoveFactionFromRoute and R
end

local function ChooseFaction(row, R)
    local s = row.src
    local chosen, items = {}, {}
    for _, id in ipairs(R.RouteFactions()) do chosen[id] = true end
    local model = R.RealModel(R.CurrentModel())
    local function CanAdd()
        local current = row.src
        return current and current.key == s.key and current.enabled and not current.ctx.blocked and Free(current.ctx) > 0
    end
    for _, fm in ipairs(model and model.factions or {}) do
        local id = fm.faction.id
        local selected = chosen[id]
        if selected or ((fm.available or 0) > 0 and not fm.faction.noQuests) then
            items[#items + 1] = {
                text = (selected and "Remove " or "Add ") .. fm.faction.name,
                disabled = not selected and (not s.enabled or s.ctx.blocked ~= nil or Free(s.ctx) == 0),
                onClick = function()
                    if selected then R.RemoveFactionFromRoute(id) elseif CanAdd() then R.AddFactionToRoute(id) end
                    s.ctx.redraw()
                end,
            }
            chosen[id] = nil
        end
    end
    for id in pairs(chosen) do
        local faction = id
        items[#items + 1] = { text = "Remove " .. (ns.Reputation.FactionName(id) or tostring(id)), onClick = function()
            R.RemoveFactionFromRoute(faction)
            s.ctx.redraw()
        end }
    end
    if s.enabled and not s.ctx.blocked and (s.count or 0) > 0 and Free(s.ctx) > 0 then
        table.insert(items, 1, { text = "Add chosen factions again", onClick = function()
            if CanAdd() then ns.RoutePlanner.AddSources({ s.key }, row.src.ctx.message) end
        end })
    end
    if not model or #items == 0 then
        items[#items + 1] = { text = "Open Reputation", onClick = function() ns.Hub.Open("reputation") end }
    end
    UI.DropdownMenu(row.addTool, items)
end

local function Active(row)
    local s = row.src
    return s ~= nil and not s.ctx.blocked and s.enabled and (s.count or 0) > 0 and Free(s.ctx) > 0
end

local function Scope(tip, s)
    if s.scope then tip[#tip + 1] = { left = s.scope, grey = true } end
end

local function AddTip(row)
    local s = row.src
    if FactionPicker(row) then
        return { { left = "Choose rep givers", gold = true }, { left = "Add or remove factions from the route.", grey = true } }
    end
    local reason = (s.ctx.blocked or not s.enabled or (s.count or 0) == 0) and Reason(row) or nil
    local tip = { { left = "Add " .. s.title, gold = true } }
    if reason then
        tip[2] = { left = reason, grey = true }
        Scope(tip, s)
        return tip
    end
    local free = Free(s.ctx)
    tip[2] = { left = UI.Plural(s.count, "1 new stop", "%d new stops"), grey = true }
    Scope(tip, s)
    if s.ctx.active then
        tip[#tip + 1] = { left = free .. " of " .. ns.RouteMix.STOP_CAP .. " stop slots free", grey = true }
    end
    if s.count > free and free > 0 then tip[#tip + 1] = { left = (s.count - free) .. " will be left out.", grey = true } end
    if Active(row) and InCombatLockdown() then tip[#tip + 1] = { left = "Runs after combat.", grey = true } end
    return tip
end

local function SwitchTip(row)
    local s = row.src
    local tip = {
        { left = (s.enabled and "Switch off " or "Switch on ") .. s.title, gold = true },
        { left = s.enabled and "Included in plans." or "Switched off.", grey = true },
    }
    if next(ns.RouteMix.Routed(s.key)) then tip[3] = { left = "Its stops stay until you refresh.", grey = true } end
    return tip
end

local function RowTip(row)
    local s = row.src
    if not s then return end
    local tip = { { left = s.title, gold = true }, { left = Reason(row) or UI.Plural(s.count, "1 new stop", "%d new stops") } }
    Scope(tip, s)
    return tip
end

local function Add(row)
    local R = FactionPicker(row)
    if R then ChooseFaction(row, R); return end
    if not Active(row) then return end
    ns.RoutePlanner.AddSources({ row.src.key }, row.src.ctx.message)
end

local function Switch(row)
    local s = row.src
    if not s then return end
    ns.RouteMix.SetEnabled(s.key, not s.enabled)
    s.ctx.redraw()
end

local function Tool(row, icon, tip, onClick)
    local tool = UI.IconButton(row, {
        icon = icon, size = TOOL, dot = true, idleAlpha = UI.IDLE_ALPHA,
        tooltip = function() return tip(row) end,
        onClick = function() onClick(row) end,
    })
    tool.rowTip = tip
    return tool
end

local function Pooled(panel, i)
    panel.sourceRows = panel.sourceRows or {}
    local row = panel.sourceRows[i]
    if not row then
        row = UI.TwoLineRow(panel:Body(), { height = ROW })
        row.tipFn = function() return RowTip(row) end
        row.addTool = Tool(row, "add", AddTip, Add)
        row.switchTool = Tool(row, "checkmark", SwitchTip, Switch)
        panel.sourceRows[i] = row
    end
    return row
end

local function Note(s, routed)
    if routed > 0 then return routed .. " in route" end
    if s.ctx.active then return end
    if not s.enabled then return "Excluded" end
    if s.count == nil then return "Not loaded" end
    if s.count == 0 then return "None ready" end
    if s.key == "books-here" then return "This continent" end
    if s.key == "books-all" then return "Every continent" end
end

local function Draw(panel, i, line, ctx)
    local row = Pooled(panel, i)
    local key = line.key
    local enabled = ns.RouteMix.Enabled(key)
    local count = enabled and ctx.counts[key] or nil
    local routed = ctx.active and ns.RouteMix.RoutedStops(key) or 0
    local held = enabled and count == 0 and routed > 0
    local short = SHORT[key]
    local title = short and short.title or line.title
    row.src = { key = key, title = title, scope = short and short.scope, enabled = enabled, count = count, held = held, ctx = ctx }
    local spec = ns.RouteSources.Get(key)
    local value, color
    if not enabled then
        value, color = "off", "grey"
    elseif count == nil then
        value, color = "-", "grey"
    elseif count == 0 then
        value, color = (not held) and "0" or nil, "grey"
    else
        value, color = "+" .. count, not ctx.blocked and Free(ctx) > 0 and "green" or "grey"
    end
    row:Set({
        icon = (not held) and (spec and spec.stopIcon or DEFAULT_ICON) or nil, done = held or nil,
        title = title, titleColor = "white", value = value, valueColor = color,
        note = Note(row.src, routed),
        dim = not enabled, tooltip = (not enabled or (count or 0) == 0 or short) and row.tipFn or nil,
    })
    row.switchTool.idleAlpha = (not enabled) and UI.IDLE_ALPHA or nil
    row.switchTool:SetActive(true)
    row.addTool:SetActive(not not FactionPicker(row) or Active(row))
    row:SetTools({ row.addTool, row.switchTool })
    for _, t in ipairs(row.tools) do
        if t.klhHover and t.rowTip then UI.ShowLinesTooltip(t, t.rowTip(row)) end
    end
    return row
end

local function CountText(ctx)
    if not ctx.active then
        local on = 0
        for _, line in ipairs(ctx.lines) do
            if ns.RouteMix.Enabled(line.key) then on = on + 1 end
        end
        return on .. " of " .. #ctx.lines .. " on"
    end
    if ctx.legs >= ns.RouteMix.STOP_CAP then return "full" end
    local best, known = {}, false
    for _, line in ipairs(ctx.lines) do
        local n = ns.RouteMix.Enabled(line.key) and ctx.counts[line.key]
        if n then
            known = true
            local spec = ns.RouteSources.Get(line.key)
            local group = spec and spec.dedup or line.key
            best[group] = math.max(best[group] or 0, n)
        end
    end
    if not known then return "" end
    local total = 0
    for _, n in pairs(best) do total = total + n end
    return total > 0 and ("+" .. total .. " new") or "nothing new"
end

function Sources.Fill(panel, ctx)
    assert(ctx.redraw, "ctx.redraw")
    panel:SetTitle(ctx.active and "Add to route" or "Sources")
    panel:SetCount(CountText(ctx))
    local rows = {}
    for i, line in ipairs(ctx.lines) do rows[i] = Draw(panel, i, line, ctx) end
    return panel:Stack(rows, { columns = 2 })
end
