local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window",
    "ProgressBar", "Grid", "TitleBand", "Panel", "TwoLineRow", "FactLine", "Confirm", "Menu" }
local STATES = assert(loadfile(".tools/tests/route_board_states.lua"))()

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

local function Leg(i, key)
    return {
        number = i, steps = {}, transit = {},
        stop = { name = "NPC " .. i, zone = "Zone " .. i, mapID = 1, x = i / 100, y = 0.5, questIds = { i, i + 100 },
            quests = { "Quest " .. i, "Quest " .. (i + 100) }, levels = { false, false }, sourceKeys = { key or "quests", key or "quests" } },
    }
end

local function StateLeg(i, spec, done)
    local ids, keys, levels = {}, {}, {}
    for k in ipairs(spec[3]) do ids[k], keys[k], levels[k] = i * 100 + k, spec[4], false end
    local steps = {}
    for k, step in ipairs(spec[6] or {}) do steps[k] = { kind = step.kind, from = step.from, to = step.to, passed = step.passed } end
    return {
        number = i, steps = steps, transit = {}, time = spec[5], done = done or nil,
        stop = { name = spec[1], zone = spec[2], mapID = 1, x = i / 100, y = 0.5, questIds = ids,
            quests = { unpack(spec[3]) }, levels = levels, sourceKeys = keys },
    }
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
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
    addon("Core/Reputation.lua"); addon("Features/RepFinder/UI/Style.lua"); addon("Features/RepFinder/UI/ItemEntry.lua")
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    local ctrl = false
    SetG("IsControlKeyDown", function() return ctrl end)
    local popups = {}
    SetG("StaticPopupDialogs", {})
    SetG("StaticPopup_Show", function(key, text, _, data) popups[#popups + 1] = { key = key, text = text, data = data }; return {} end)
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end
    if opts.probe ~= false then hubFx.Probe() end

    local rp
    local place = { subzone = "Everlook", zone = "Winterspring", continent = 1414, continentName = "Kalimdor",
        provider = { key = "tomtom", label = "TomTom", arrowName = "TomTom", caps = { marks = true, arrow = true, arrival = true } } }
    local items, objectives = {}, {}
    SetG("GetSubZoneText", function() return place.subzone end)
    SetG("GetZoneText", function() return place.zone end)
    SetG("C_Item", {
        GetItemInfo = function(id) assert(id ~= nil, "GetItemInfo(nil)"); local it = items[id]; if it and not it.uncached and not it.nameOnly then return it.name, "item:" .. id, 1, 1, 1, "", "", 1, "", it.icon or id end end,
        GetItemNameByID = function(id) local it = items[id]; if it and not it.uncached then return it.name end end,
        GetItemCount = function(id) return items[id] and items[id].count or 0 end,
        GetItemIconByID = function(id) return id end,
    })
    ns.QuestItemCounts = { Objectives = function(id) return objectives[id] or {} end }
    ns.CharData("repTracker").routed = {}
    local counts = { quests = 3, writs = 0 }
    local legs, keys, arrow = {}, { "quests" }, 1
    local calls = { add = {}, skip = {}, point = {}, stop = 0, refresh = 0, count = {}, preview = {} }
    SetG("InCombatLockdown", function() return place.combat == true end)
    local function Tally(kind, key) calls[kind][key] = (calls[kind][key] or 0) + 1 end
    local function Count(key) return function() Tally("count", key); return counts[key] end end
    local function Preview(key, title)
        return function(limit)
            Tally("preview", key)
            local rows = {}
            for i = 1, math.min(counts[key] or 0, limit) do rows[i] = { name = title .. " " .. i, detail = "Zone " .. i } end
            return rows
        end
    end
    if opts.real then
        for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
        local function Dot(kind, name, x, y) return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 } end
        ns.RouteTravel.Plan = function(stops)
            local plan = { count = 0, unknown = 0, routed = 0, unreachable = 0, route = {}, total = 0, start = Dot("start", "Start", 0, 0) }
            for _, stop in ipairs(stops) do
                plan.count = plan.count + #stop.questIds
                for field, value in pairs(Dot("stop", stop.name, stop.x, stop.y)) do stop[field] = value end
                plan.route[#plan.route + 1] = { stop = stop, steps = {}, time = 10 }
                plan.routed, plan.total = plan.routed + #stop.questIds, plan.total + 10
            end
            return plan
        end
        ns.RouteWindow.Create = function() return { Render = function() end, SetTitle = function() end, Show = function() end, Hide = function() end, IsShown = function() return false end } end
        ns.Transports = {}
        SetG("hooksecurefunc", function() end)
        SetG("TomTom", false)
        SetG("IsInInstance", function() return false, "none" end)
        SetG("C_Map", { GetBestMapForUnit = function() return nil end, GetMapInfo = function() return nil end })
        SetG("CopyTable", function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end)
        SetG("wipe", function(t) for k in pairs(t) do t[k] = nil end return t end)
        SetG("WorldMapFrame", { IsShown = function() return false end, ScrollContainer = {}, HookScript = function() end })
        SetG("C_QuestLog", { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end })
        local hbd = { GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * 1000, y * 1000, 0 end end,
            GetPlayerWorldPosition = function() return 0, 0, 0 end, GetAllMapIDs = function() return {} end, GetZoneCoordinatesFromWorld = function() end }
        rp = ns.RoutePlanner
        rp.Init({ hbd = hbd, onRefresh = function() end })
        legs = ns.RouteState.legs
    else
        for _, f in ipairs({ "RouteSources", "RouteMix", "RouteRows", "RouteStopRow", "RouteSourcesPanel", "RouteStopItems", "RouteStopColumns", "RouteCurrentStop", "RouteStart", "RouteStopsPanel", "RoutePage" }) do addon("Features/TurnInRoute/" .. f .. ".lua") end
        local Src = ns.RouteSources
        Src.Register("quests", { title = "Quests", order = 1, count = Count("quests"), preview = Preview("quests", "Quest giver"), collect = function() return {} end })
        Src.Register("writs", { title = "Writs", order = 2, rowIcon = "hubWrits", count = Count("writs"), preview = Preview("writs", "Writ clerk"), collect = function() return {} end })
        Src.Register("repgivers", { title = "Rep givers", order = 3, stopIcon = "questAvailable", count = Count("repgivers"), preview = Preview("repgivers", "Rep giver"), hint = function() return counts.repgiversHint end, collect = function() return {} end })
        Src.Register("repitems", { title = "Rep hand-ins", order = 4, verb = "Hand in", rowIcon = "hubReputation", count = Count("repitems"), preview = Preview("repitems", "Quartermaster"), collect = function() return {} end })
        for _, b in ipairs({ { "books-here", "Books on this continent" }, { "books-all", "Books on all continents" } }) do
            Src.Register(b[1], { title = b[2], order = 0, hidden = true, dedup = "books", count = Count(b[1]), preview = Preview(b[1], "Book"), collect = function() return {} end, verb = "Pick up", stopIcon = "loreBook" })
        end
        rp = {}
        ns.RoutePlanner = rp
        function rp.Ready() return not place.notReady end
        function rp.RouteSerial() return 1 end
        function rp.Active() return #legs > 0 end
        function rp.LegCount() local n = 0; for _, l in ipairs(legs) do if not l.done then n = n + 1 end end; return n end
        function rp.View()
            local words = Src.Words(keys)
            local p = place.provider
            local guidance = p and { label = p.label, arrow = p.caps.arrow == true, arrowName = p.arrowName or p.label }
            return ns.RouteRows.View(legs, { arrowLeg = legs[arrow], words = words, empty = true, sourceOf = Src.Get,
                guidance = guidance, paused = place.paused, finished = place.finished, planning = Src.Planning() }), words
        end
        function rp.AddSources(k, done) calls.add[#calls.add + 1] = { keys = k, done = done } end
        function rp.SkipLeg(leg) calls.skip[#calls.skip + 1] = leg end
        function rp.PointAt(leg) calls.point[#calls.point + 1] = leg end
        function rp.Abort() calls.stop = calls.stop + 1 end
        addon("Features/TurnInRoute/RouteStop.lua")
        function rp.RefreshRoute() calls.refresh = calls.refresh + 1 end
        ns.RouteState = { legs = legs }
        addon("Features/TurnInRoute/RouteProgress.lua")
        ns.RouteTravel = {
            PlayerContinent = function() return place.continent end,
            ContinentOf = function(id) if id == place.continent then return id, place.continentName end end,
        }
        ns.Waypoints = { Provider = function() return place.provider end }
    end

    local fx = { ns = ns, env = env, errors = errors, hubFx = hubFx, skinned = opts.skinned == true, counts = counts, calls = calls, legs = legs, rp = rp, popups = popups,
        place = place, items = items, objectives = objectives, routed = ns.CharData("repTracker").routed }
    local build = ns.RoutePage.HubSection.build
    ns.RoutePage.HubSection.build = function(...)
        fx.page = build(...)
        return fx.page
    end
    ns.Hub.RegisterSection(ns.RoutePage.HubSection, nil)
    hubFx.Other()
    function fx.SetLegs(n, key)
        for i = #legs, 1, -1 do legs[i] = nil end
        for i = 1, n do legs[i] = Leg(i, key) end
        if key then keys = { key } end
    end
    function fx.Keys(list) keys = list end
    local function Apply(name)
        local st = assert(STATES[name], "route_page_fixture: unknown state " .. tostring(name))
        fx.state = name
        for k in pairs(counts) do counts[k] = nil end
        for k, v in pairs(st.counts) do counts[k] = v end
        for _, line in ipairs(ns.RoutePage.Lines()) do ns.RouteMix.SetEnabled(line.key, not (st.off and st.off[line.key])) end
        for i = #legs, 1, -1 do legs[i] = nil end
        local seen, order = {}, {}
        for i, spec in ipairs(st.legs) do
            legs[i] = StateLeg(i + (st.first or 1) - 1, spec, st.done and st.done[i])
            if not seen[spec[4]] then seen[spec[4]], order[#order + 1] = true, spec[4] end
        end
        keys = #order > 0 and order or { "quests" }
        arrow = st.arrow or 1
        place.paused, place.finished, place.combat, place.notReady = st.paused, st.finished, st.combat, st.notReady
        ns.CharData("turnInRoute").leftOut = st.leftOut or 0
    end
    function fx.SetState(name)
        Apply(name)
        ns.Hub.Refresh()
        env.RunTimers()
    end
    function fx.SetLegsTime(i, seconds) legs[i].time = seconds end
    function fx.Flush() env.RunTimers() end
    function fx.Ctrl(on) ctrl = on end
    function fx.Arrow(n) arrow = n end
    function fx.Paused(on) place.paused = on end
    function fx.Finished(on) place.finished = on end
    function fx.Open()
        assert(hubFx.Open("route"), "route_page_fixture: the Route section did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        fx.hub = hubFx.Frame()
        return fx.hub
    end
    function fx.Done()
        eq(#errors, 0, "route_page_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    if opts.legs then fx.SetLegs(opts.legs) end
    if opts.state then Apply(opts.state) end
    fx.Open()
    return fx
end
