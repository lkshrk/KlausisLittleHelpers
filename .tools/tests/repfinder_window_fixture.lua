local TT = dofile(".tools/tests/tomtom_stub.lua")
local CORE = { "Palette", "Textures", "Style", "FilterButton", "SearchBox", "Button", "IconButton", "ScrollArea", "ProgressBar", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "Section", "RequirementLine", "Window" }
local FEATURE = { "Data/Currencies", "Logic/Standing", "Logic/Grouping", "Currencies", "State", "Givers", "Professions", "Map", "RewardQuest", "Vendors", "MapMarks", "RouteGivers", "UI/Style", "UI/Crest", "UI/TopFrame", "UI/FactionRow", "UI/HubFactions",
    "UI/SearchBox", "UI/FilterButton", "UI/PageActions", "UI/WritLink", "UI/Overview", "UI/QuestRow", "UI/StepRow", "UI/QuestList", "UI/ItemEntry",
    "UI/DetailBody", "UI/DetailMapButton", "UI/DetailPage", "UI/VendorLine", "UI/RewardsPage", "UI/FactionPage", "UI/Page" }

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

local function Rec(id, extra)
    local r = { id = id, name = "Q" .. id, rep = 100, questLevel = 50, level = 45, requirements = {}, items = {}, chain = {},
        giver = { name = "G", zone = "Felwood", mapID = 1448, x = 0.1, y = 0.2 }, canStart = true }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end

local function Model()
    local a = Rec(100, { objective = "Do it.", requirements = { { kind = "quest", text = "Complete Q99", met = false }, { kind = "level", text = "Level 40", met = true } },
        items = { { id = 1, name = "Key", have = 0, need = 2, icon = 1 } }, hint = { text = "A hint." },
        losses = { { id = 92, name = "Centaur", amount = 100 } },
        chain = { { id = 99, name = "Q99", state = "done" }, { id = 100, name = "Q100", state = "current" } } })
    local b = Rec(101)
    local c, d = Rec(102, { repeatable = true }), Rec(103, { canStart = false, reason = "Requires Friendly" })
    local e = Rec(105, { canStart = false, reason = "Requires Jewelcrafting", profession = { name = "Jewelcrafting", missing = true } })
    local f = Rec(106, { sharedFrom = 9101, shared = true, giver = { name = "Gazlowe", zone = "Tanaris", mapID = 1446, x = 0.5, y = 0.5 } })
    local fm = { faction = { id = 576, name = "Timbermaw Hold", home = "Felwood", group = "classic", icon = "i",
        note = "Kill furbolgs in Felwood and Winterspring, then hand in their beads and feathers at Timbermaw Hold" }, upcoming = "Soon.",
        standing = { label = "Neutral", reaction = 4, cur = 1969, max = 3000 }, next = { standing = "Friendly", items = { "Pattern" } },
        recs = { [100] = a, [101] = b, [102] = c, [103] = d, [105] = e, [106] = f }, total = 4, done = 0, available = 1, open = 1, repNow = 100, discovered = true,
        rewards = { [4] = { 12, 13 }, [5] = { 10, 11 } }, completed = { [104] = Rec(104, { state = "done", canStart = false }) },
        groups = { zones = { { name = "Felwood", quests = { a, b } } }, repeatable = { c }, later = { d },
            professions = { { name = "Jewelcrafting", quests = { e } } }, shared = { f } } }
    local other = { faction = { id = 529, name = "Argent Dawn", group = "classic", icon = "i" }, standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 },
        total = 0, done = 0, available = 0, open = 0, repNow = 0, discovered = false, groups = { zones = {}, repeatable = {}, later = {} } }
    local exalted = { faction = { id = 270, name = "Zandalar Tribe", group = "cities", icon = "i" }, standing = { label = "Exalted", reaction = 8, cur = 999, max = 999 },
        total = 1, done = 1, available = 0, open = 0, repNow = 0, discovered = true, allDone = true, exalted = true, groups = { zones = {}, repeatable = {}, later = {} } }
    local model = { factions = { fm, other, exalted }, byId = { [576] = fm, [529] = other, [270] = exalted }, available = 1, loading = false }
    return model, fm, a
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
    addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/QuestItemCounts.lua")
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or { collapsed = {} }; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install()
    local tracker
    if opts.tracker then
        tracker = { tracked = {}, session = ({ switch = { faction = 529 }, tracking = { faction = 576 }, auto = {} })[opts.tracker] }
        local RT = {}
        local function Notify() ns.Hub.Refresh() end
        function RT.Current() return tracker.session end
        function RT.Start(id)
            tracker.session = { faction = id, manual = id ~= nil }
            tracker.started = (tracker.started or 0) + 1
            Notify()
        end
        function RT.SetFaction(id)
            tracker.session.faction, tracker.session.manual = id, id ~= nil
            Notify()
        end
        function RT.Stop() tracker.session = nil; Notify() end
        function RT.Track(id)
            tracker.tracked[#tracker.tracked + 1] = id
            if tracker.session then RT.SetFaction(id) else RT.Start(id) end
        end
        RT.MODE = { stop = function() RT.Stop() end }
        ns.RepTracker, tracker.RT = RT, RT
    end
    local planner
    if opts.planner then
        planner = { added = {}, removed = {}, ready = opts.planner == "ready" }
        ns.RoutePlanner = {
            Ready = function() return planner.ready end,
            AddSources = function(keys) planner.added[#planner.added + 1] = keys[1]; C_Timer.After(0, function() ns.Hub.Refresh() end) end,
            StopDoneMany = function(ids) planner.removed[#planner.removed + 1] = #ids end,
        }
    end
    if opts.chosen then ns.CharData("repFinder").routeFactions = { [576] = true } end
    for _, f in ipairs(FEATURE) do addon("Features/RepFinder/" .. f .. ".lua") end
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end

    local R = ns.RepFinder
    SetG("TomTom", TT({ AddWaypoint = function() end }))
    SetG("C_Map", { GetMapInfo = function(id) return { mapID = id, name = "Map " .. id } end })
    R.RewardItems = { Prefetch = function() end, Get = function(id) return "Reward " .. id, 123, 3 end, Retry = function() end, Failed = function() return false end }
    ns.Data.RepRewardVendors = { [576] = { { npc = 11557, name = "Meilosh" }, { npc = 2, name = "Nowhere" } } }
    SetG("UnitFactionGroup", function() return "Alliance" end)
    R.LocateNpc = function(id, name)
        if id == 11557 then return { name = name, npcId = id, mapID = 1448, x = 0.656, y = 0.028, zone = "Felwood" } end
        return { name = name, npcId = id }
    end
    ns.Data.RepRewardSources = { [576] = { [12] = { kind = "quest", quest = 101, name = "Q101" }, [13] = { kind = "quest", quest = 104, name = "Q104" } } }
    ns.Data.RepRewardCosts = { [576] = { [10] = { { kind = "money", amount = 12345 } }, [11] = { { kind = "item", id = 5, amount = 2 } } } }

    local model, fm, a = Model()
    for i = 1, opts.extraFactions or 0 do
        local extra = { faction = { id = 9000 + i, name = "Faction " .. i, group = "classic", icon = "i" },
            standing = { label = "Neutral", reaction = 4, cur = 100 * i, max = 3000 },
            total = i, done = 0, available = i, open = i, repNow = 0, discovered = true, groups = { zones = {}, repeatable = {}, later = {} } }
        model.factions[#model.factions + 1] = extra
        model.byId[extra.faction.id] = extra
    end
    local currencyInfo, real
    if opts.currency then
        currencyInfo = { quantity = 80, maxQuantity = 0, discovered = true, name = "Tarnished Undermine Real", iconFileID = 99 }
        SetG("C_CurrencyInfo", { GetCurrencyInfo = function() return currencyInfo end })
        real = R.CurrencyModel(ns.Data.RepCurrencies[1])
        model.factions[#model.factions + 1] = real
        model.byId[real.faction.id] = real
    end
    local build = R.HubSection.build
    R.HubSection.build = function(...)
        local page = build(...)
        page.model = model
        return page
    end
    if opts.writs then
        ns.WritPlanner = { OpenWindow = function() end }
    end
    if opts.repHub then
        local hub = { section = R.HubSection }
        for k, v in pairs(opts.repHub) do hub[k] = v end
        ns.Hub.AddFeature({ key = "RepFinder", title = "Rep Finder", hub = hub })
    else
        hubFx.Register(R.HubSection, "RepFinder")
    end
    hubFx.Probe()
    hubFx.Other()
    R.ShowPage = function() end
    assert(hubFx.Open("reputation") and #errors == 0, "repfinder_window_fixture: the Reputation section did not open: " .. table.concat(errors, "; "))
    local win = R.window
    ns.CharData("repFinder").favourites = { 529 }
    win.overview:Show(); win.overview:Update(model, R.Settings(), R.OverviewOptions())
    R.SetSearch("zzz"); win.overview:Update(model, R.Settings(), R.OverviewOptions()); R.SetSearch(nil)
    win.overview:Update(model, R.Settings(), R.OverviewOptions())
    R.SetCollapsed("repeatable", false); R.SetCollapsed("later", false)
    win.page:Show(); win.page:Update(fm, { selected = { [576] = 100 }, expanded = { [100] = true } })
    win.page:SetView("rewards"); win.page:SetView("quests")
    win.page.detail:Update(nil, fm, {})
    win.page.detail:Update(a, fm, { selected = { [576] = 100 } })
    for _, fn in ipairs(looks) do fn() end

    local fixture = { hubFx = hubFx, errors = errors, win = win, hub = hubFx.Frame(), model = model, fm = fm, rec = a, R = R, tracker = tracker, planner = planner, env = env, ns = ns, skinned = opts.skinned == true,
        currency = real, currencyInfo = currencyInfo }
    function fixture.ClearErrors()
        for i = #errors, 1, -1 do errors[i] = nil end
    end
    function fixture.Done()
        eq(#errors, 0, "repfinder_window_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    return fixture
end
