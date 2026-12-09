local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window" }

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

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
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
    local ctrl = false
    SetG("IsControlKeyDown", function() return ctrl end)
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
    local counts = { quests = 3, writs = 0 }
    local legs, keys, arrow = {}, { "quests" }, 1
    local calls = { add = {}, skip = {}, point = {}, stop = 0, refresh = 0 }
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
        for _, f in ipairs({ "RouteSources", "RouteMix", "RouteRows", "RouteStopRow", "RoutePage" }) do addon("Features/TurnInRoute/" .. f .. ".lua") end
        local Src = ns.RouteSources
        Src.Register("quests", { title = "Quests", order = 1, count = function() return counts.quests end, collect = function() return {} end })
        Src.Register("writs", { title = "Writs", order = 2, count = function() return counts.writs end, collect = function() return {} end })
        Src.Register("repgivers", { title = "Rep givers", order = 3, count = function() return counts.repgivers end, hint = function() return counts.repgiversHint end, collect = function() return {} end })
        Src.Register("repitems", { title = "Rep hand-ins", order = 4, count = function() return counts.repitems end, collect = function() return {} end })
        for _, b in ipairs({ { "books-here", "Books on this continent" }, { "books-all", "Books on all continents" } }) do
            Src.Register(b[1], { title = b[2], order = 0, hidden = true, count = function() return counts[b[1]] end, collect = function() return {} end, verb = "Pick up", stopIcon = "loreBook" })
        end
        rp = {}
        ns.RoutePlanner = rp
        function rp.Active() return #legs > 0 end
        function rp.LegCount() local n = 0; for _, l in ipairs(legs) do if not l.done then n = n + 1 end end; return n end
        function rp.View()
            local words = Src.Words(keys)
            return ns.RouteRows.View(legs, { arrowLeg = legs[arrow], words = words, empty = true, sourceOf = Src.Get,
                guidance = { label = "TomTom", arrow = true, arrowName = "TomTom" } }), words
        end
        function rp.AddSources(k, done) calls.add[#calls.add + 1] = { keys = k, done = done } end
        function rp.SkipLeg(leg) calls.skip[#calls.skip + 1] = leg end
        function rp.PointAt(leg) calls.point[#calls.point + 1] = leg end
        function rp.Abort() calls.stop = calls.stop + 1 end
        function rp.RefreshRoute() calls.refresh = calls.refresh + 1 end
    end

    local fx = { ns = ns, env = env, errors = errors, hubFx = hubFx, skinned = opts.skinned == true, counts = counts, calls = calls, legs = legs, rp = rp }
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
    function fx.Ctrl(on) ctrl = on end
    function fx.Arrow(n) arrow = n end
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
    fx.Open()
    return fx
end
