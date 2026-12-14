local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ProgressBar", "ZoneHeader", "EmptyState",
    "HideToggle", "Window", "Grid", "TitleBand", "ColumnHeader", "Panel", "TwoLineRow", "StatCell", "FactLine" }
local STRETCH = "UIMenuButtonStretchTemplate"
local READY = { typical = 4, sparse = 0, full = 12, variant = 4 }
local FACTIONS = { typical = 6, sparse = 1, full = 15, variant = 8 }

local function Facade(accent, looks)
    local function Noop() end
    return {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = function(fn) looks[#looks + 1] = fn end,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop,
    }
end

local function Pooled(panel, key, n, make)
    panel.pool = panel.pool or {}
    local list = {}
    for i = 1, n do
        local k = key .. i
        panel.pool[k] = panel.pool[k] or make(i)
        list[i] = panel.pool[k]
    end
    return list
end

local function Band(page, UI)
    local band = UI.TitleBand(page)
    page.band = band
    band:SetTitle("Layout")
    band:SetSummary("6 ready now", "2 running")
    local function Tab(text)
        local b = UI.Style.Button(band, { text = text, width = 60, height = 22, template = STRETCH, onClick = function() end })
        b.bandTab = true
        return b
    end
    band.tabRep, band.tabFavor = Tab("Rep"), Tab("Favor")
    band.hide = UI.HideToggle(band, { title = "Hide completed", shownText = "Completed rows are shown.",
        hiddenText = "Completed rows are hidden.", onToggle = function() end })
    band.plan = UI.Style.Button(band, { text = "Plan route", width = 96, height = 22, template = STRETCH, onClick = function() end })
    band:SetActions({ band.tabRep, band.tabFavor, band.hide, band.plan })
end

local function Tool(UI, parent, icon)
    return UI.IconButton(parent, { size = 16, icon = icon, onClick = function() end,
        tooltip = { { left = "Add", gold = true }, { left = "Adds one to the list.", grey = true } } })
end

local function Panels(page, UI)
    local function Make(name, opts)
        local p = UI.Panel(page, opts)
        p.gridName = name
        return p
    end
    local ready = Make("ready", { slot = { 0, 6, 0, 4 }, title = "Ready now", count = "6", scroll = true })
    local progress = Make("progress", { slot = { 0, 6, 4, 2 }, title = "Progress" })
    local running = Make("running", { slot = { 6, 6, 0, 2 }, title = "Running" })
    local factions = Make("factions", { slot = { 6, 6, 2, 4 }, title = "Factions", footer = true, scroll = true })
    factions:AddTool("add", Tool(UI, page, "add"))
    factions:AddTool("reset", Tool(UI, page, "reset"))
    factions:SetFooter("Kept per character")

    local data = {
        { title = "Books", value = "31 / 40", cur = 31, max = 40, ticks = { 0.25, 0.5, 0.625, 0.875 }, detail = "4 more to next reward" },
        { title = "Reputation", value = "5", cur = 5, max = 12, detail = "quests to pick up", detail2 = "2 in progress", section = "reputation" },
        { title = "Stops", value = "9", detail = "on the route" },
    }
    page.cells = {}
    for i, d in ipairs(data) do
        page.cells[i] = UI.StatCell(progress:Body())
        page.cells[i]:SetCell(d)
    end
    progress:Cells(page.cells)
    page.panels = { ready, progress, running, factions }
    return ready, running, factions
end

local function FillReady(UI, panel, n)
    local rows = Pooled(panel, "row", n, function()
        local row = UI.TwoLineRow(panel:Body(), { height = 36 })
        row.tool = Tool(UI, row, "add")
        row.tool2, row.tool3 = Tool(UI, row, "skip"), Tool(UI, row, "pageNext")
        row.tool2:Hide(); row.tool3:Hide()
        return row
    end)
    for i, row in ipairs(rows) do
        if i == 1 then
            row:Set({ done = true, title = "Everything handed in" })
            row:SetTools({ row.tool })
        elseif i == 2 then
            row:Set({ icon = "writHigh", iconColor = "warn", title = "Quest turn-ins " .. i, detail = "Requires: Auctionator",
                detailColor = "red" })
            row:SetTools({ row.tool, row.tool2, row.tool3 })
        elseif i == 3 then
            row:Set({ icon = "hubReputation", title = "Rep: Argent Dawn", detail = "Honored", bar = { cur = 30, max = 120, color = "green" } })
            row:SetTools({ row.tool })
        else
            row:Set({ icon = "hubRoute", title = "Quest turn-ins " .. i, detail = "Kalimdor and a longer zone name " .. i, value = tostring(i) })
            row:SetTools({ row.tool })
        end
    end
    panel:SetEmpty(n == 0 and { heading = "Nothing ready right now." } or nil)
    panel:Stack(rows)
end

local function FillRunning(UI, panel, long, columns)
    local lines = Pooled(panel, "line", 3, function() return UI.FactLine(panel:Body()) end)
    lines[1]:SetFact("Elapsed", "00:12:40")
    lines[2]:SetFact("Gained", "+1,240", "green")
    lines[3]:SetFact("Next", long and string.rep("A very long value that cannot fit its line. ", 3) or "Honored")
    lines[1].stackX = columns and (UI.Layout.LABEL_X - UI.Grid.INSET) or nil
    panel:Stack(lines, { columns = columns })
end

local function FillFactions(UI, panel, n)
    local zone = Pooled(panel, "zone", 1, function()
        local h = UI.ZoneHeader(panel:Body(), function() end)
        h:SetLocked(true)
        return h
    end)[1]
    zone:Set("classic", "Classic", n, false)
    local rows = Pooled(panel, "row", n, function() return UI.TwoLineRow(panel:Body(), { height = 26 }) end)
    local list = { zone }
    for i, row in ipairs(rows) do
        row:Set({ icon = "hubReputation", title = "Argent Dawn " .. i, note = "Honored", value = "+120", dim = i == 2 })
        row:SetSelected(i == 1)
        list[#list + 1] = row
    end
    panel:Stack(list)
end

return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    env.realWidths = opts.realWidths and true or false
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end
    hubFx.Probe()

    local UI = ns.UI
    local fx = { ns = ns, env = env, errors = errors, hubFx = hubFx, state = opts.state or "typical" }
    local ready, running, factions, tall

    local function Rebuild()
        local state = fx.state
        local page = fx.page
        local variant = state == "variant"
        local full = state == "full"
        page.band:SetTitle(full and "Layout of a page whose title runs on and on past its actions" or "Layout")
        ready:SetCount(full and "12 ready now across Kalimdor, the Eastern Kingdoms and the Outland zones" or "6")
        FillReady(UI, ready, READY[state])
        running:SetShown(not variant)
        if not variant then FillRunning(UI, running, state == "full", state == "sparse" and 2 or nil) end
        factions:SetShown(not variant)
        if tall then tall:SetShown(variant) end
        if variant then
            if not tall then
                tall = UI.Panel(page, { slot = { 6, 6, 0, 6 }, title = "Factions", footer = true, scroll = true })
                tall.gridName = "factions"
                tall:SetFooter("Kept per character")
            end
            tall:Show()
            FillFactions(UI, tall, FACTIONS[state])
            page.panels = { ready, page.panels[2], tall }
        else
            FillFactions(UI, factions, FACTIONS[state])
            page.panels = { ready, page.panels[2], running, factions }
        end
    end

    function fx.SetState(state)
        assert(READY[state], "layout_fixture: unknown state " .. tostring(state))
        fx.state = state
        Rebuild()
        env.RunTimers()
    end

    hubFx.Register({
        id = "layout", group = "tools", order = 95, title = "Layout",
        build = function(host, width, height)
            local page = CreateFrame("Frame", nil, host)
            page:SetAllPoints(host)
            page:SetSize(width, height)
            fx.page = page
            Band(page, UI)
            ready, running, factions = Panels(page, UI)
            Rebuild()
            return page
        end,
        show = function() end,
    }, "Layout")
    assert(hubFx.Open("layout"), "layout_fixture: the layout section did not open: " .. table.concat(errors, "; "))
    env.RunTimers()
    fx.hub = hubFx.Frame()

    function fx.Done()
        eq(#errors, 0, "layout_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    return fx
end
