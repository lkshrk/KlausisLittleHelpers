local _, ns = ...
local UI = ns.UI

local Features = {}
ns.HubFeatures = Features

local ROW, COLUMNS, TRACKS = 36, 2, 6
local FALLBACK_ICON = "hubFeatures"
local NEW_ON_RETAIL = not ns.IS_FOREVER
local ADDED_SINCE_0_8_0 = { BossNotes = true, SoulstoneReminder = NEW_ON_RETAIL, QuestieRXPSync = NEW_ON_RETAIL, LayerPrompt = NEW_ON_RETAIL }

local function Listed(spec)
    return spec.intro ~= nil and not ns.EnableFailed(spec.key) and ns.Relevant(spec)
end

function Features.Store()
    local global = ns.GetDB().global
    local store = global.features
    if type(store) ~= "table" then
        store = { seen = {}, hinted = {} }
        global.features = store
        for _, key in ipairs(ns.featureOrder) do
            if not (global.hubIntroShown and ADDED_SINCE_0_8_0[key]) then store.seen[key] = true end
        end
    end
    return store
end

local function OpenPage(spec)
    local section = spec.hub and spec.hub.section
    local open = spec.intro.open or (section and section.id)
    if type(open) == "function" then return open, "Open" end
    if open then return function() ns.Hub.Open(open) end, "Open" end
    return function() ns.OpenFeatureOptions(spec.key) end, "Settings"
end

local function TurnOn(spec)
    ns.GetSettings(spec.key).enabled = true
    ns.ApplyFeature(spec.key)
    if ns.NotifyOptionsChanged then ns.NotifyOptionsChanged() end
end

function Features.State(spec)
    local missing = ns.MissingAddons(spec, ns.AddonLoaded)
    if #missing > 0 then
        return { group = "missing", detail = (ns.RequiresText(missing, ns.AddonTitle):gsub("^Requires: ", "Needs ")) }
    end
    if not ns.IsRunning(spec.key) then
        if ns.SwitchesLive(spec) then
            return { group = "needs", action = "Turn on", run = function() TurnOn(spec) end }
        end
        return { group = "needs", action = "Settings", run = function() ns.OpenFeatureOptions(spec.key) end }
    end
    if spec.intro.setup then
        local action, run = spec.intro.setup()
        if action then
            return { group = "needs", action = action, run = run or function() ns.OpenFeatureOptions(spec.key) end }
        end
    end
    local run, action = OpenPage(spec)
    return { group = "ready", action = action, run = run }
end

local function IsNew(spec)
    return not Features.Store().seen[spec.key]
end

function Features.Collect()
    local groups = { needs = {}, ready = {}, missing = {} }
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        if Listed(spec) then
            local state = Features.State(spec)
            state.spec, state.new = spec, IsNew(spec)
            local list = groups[state.group]
            list[#list + 1] = state
        end
    end
    return groups
end

function Features.Count()
    for _, key in ipairs(ns.featureOrder) do
        local spec = ns.features[key]
        if Listed(spec) and IsNew(spec) then return "New", "green" end
    end
end

local function MarkSeen()
    local seen = Features.Store().seen
    for _, key in ipairs(ns.featureOrder) do seen[key] = true end
end

local function Click(row)
    if row.run then row.run() end
end

local function Row(panel, i)
    panel.pool = panel.pool or {}
    local row = panel.pool[i]
    if not row then
        row = UI.TwoLineRow(panel:Body(), { height = ROW, onClick = Click })
        panel.pool[i] = row
    end
    return row
end

local ACTION_TIP = { Open = "Click: open it.", Settings = "Click: open its settings.", ["Turn on"] = "Click: turn it on." }

local function FillRow(row, e)
    local spec = e.spec
    local section = spec.hub and spec.hub.section
    local title = spec.title
    if e.new then title = title .. UI.Style.SEP .. "|cff" .. UI.HexCode(UI.Style.Color("green")) .. "New|r" end
    local tip = { { left = spec.title, gold = true }, { left = spec.intro.text } }
    if e.detail then tip[#tip + 1] = { left = e.detail } end
    if e.action then tip[#tip + 1] = { left = ACTION_TIP[e.action] or ("Click: " .. e.action:lower() .. "."), grey = true } end
    row.run = e.run
    row:Set({
        icon = spec.intro.icon or spec.icon or (section and section.icon) or FALLBACK_ICON,
        title = title, detail = e.detail or spec.intro.text,
        value = e.action, valueColor = e.group == "needs" and "gold" or "grey",
        tooltip = tip, dim = e.group == "missing",
    })
end

local function Fill(panel, title, entries, count)
    local rows = {}
    for i, e in ipairs(entries) do
        rows[i] = Row(panel, i)
        FillRow(rows[i], e)
    end
    panel:SetTitle(title)
    panel:SetCount(UI.FormatNumber(count))
    panel:Stack(rows, { columns = COLUMNS })
end

local function Tracks(n)
    return math.min(3, math.ceil((30 + math.ceil(n / COLUMNS) * 40) / 70))
end

local function Panel(page, name, slot)
    local panel = page.built[name]
    if panel then
        panel:Place(unpack(slot))
    else
        panel = UI.Panel(page, { slot = slot, title = "", scroll = true })
        panel.gridName = name
        page.built[name] = panel
    end
    panel:Show()
    page.panels[#page.panels + 1] = panel
    page.byName[name] = panel
    return panel
end

local function Draw(page)
    local groups = Features.Collect()
    local needs, waiting = {}, #groups.needs
    for _, e in ipairs(groups.needs) do needs[#needs + 1] = e end
    for _, e in ipairs(groups.missing) do needs[#needs + 1] = e end
    page.panels, page.byName = {}, {}
    local top = #needs > 0 and Tracks(#needs) or 0
    if top > 0 then
        Fill(Panel(page, "needs", { 0, 12, 0, top }), waiting > 0 and "Needs you" or "Needs another addon", needs,
            waiting > 0 and waiting or #needs)
    elseif page.built.needs then
        page.built.needs:Hide()
    end
    Fill(Panel(page, "ready", { 0, 12, top, TRACKS - top }), "Ready", groups.ready, #groups.ready)
    page.band:SetSummary(waiting > 0 and (waiting .. " of " .. (waiting + #groups.ready) .. " need you") or "All set up")
end

local function Build(host, width, height)
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.built, page.panels, page.byName = {}, {}, {}
    page.gridTracks = TRACKS
    page.band = UI.TitleBand(page)
    page.band:SetTitle("Features")
    page:SetScript("OnHide", MarkSeen)
    return page
end

Features.SECTION = {
    id = "features", group = "tools", order = 99, title = "Features", icon = "hubFeatures",
    build = Build, count = Features.Count, show = Draw, refresh = Draw,
}

ns.Hub.RegisterSection(Features.SECTION, nil)
if ns.RegisterSlashCommand then
    ns.RegisterSlashCommand("features", function() ns.Hub.Toggle("features") end)
end
