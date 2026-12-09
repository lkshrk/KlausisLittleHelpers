local TT = dofile(".tools/tests/tomtom_stub.lua")
local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "Menu", "ZoneHeader", "HideToggle", "EmptyState",
    "MarkButton", "RequirementLine", "Window" }
local FEATURE = { "Data/Books", "Logic", "Route", "UI/Header", "UI/BookRow", "UI/HintBlock", "UI/Page", "Books" }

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

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    env.realWidths = opts.realWidths == true
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end

    local game = { completed = {}, inLog = {}, complete = {}, counts = {}, names = {}, unknownMaps = {}, level = 60,
        mapID = not opts.noContinent and (opts.mapID or 1413) or nil, inInstance = opts.inInstance == true }
    SetG("C_QuestLog", {
        IsQuestFlaggedCompleted = function(q) return game.completed[q] == true end,
        GetLogIndexForQuestID = function(q) return game.inLog[q] and 1 or nil end,
        IsComplete = function(q) return game.complete[q] == true end,
    })
    SetG("C_Item", {
        GetItemCount = function(item) return game.counts[item] or 0 end,
        GetItemNameByID = function(item) return game.names[item] end,
    })
    SetG("C_Map", {
        GetBestMapForUnit = function() return game.mapID end,
        GetMapInfo = function(id) if not game.unknownMaps[id] then return { mapID = id, name = "Map " .. id } end end,
        SetUserWaypoint = function() end, ClearUserWaypoint = function() end, CanSetUserWaypointOnMap = function() return true end,
    })
    SetG("UiMapPoint", not opts.noGame and { CreateFromCoordinates = function() return {} end } or nil)
    SetG("C_SuperTrack", { SetSuperTrackedUserWaypoint = function() end })
    SetG("IsInInstance", function() return game.inInstance end)
    SetG("UnitLevel", function() return game.level end)
    local tomtom = { added = {}, marked = {} }
    if opts.tomtom ~= false then
        function tomtom.AddWaypoint(_, mapID, x, y, o)
            tomtom.added[#tomtom.added + 1] = { mapID = mapID, x = x, y = y, opts = o }
        end
        function tomtom.WaypointExists(_, mapID, x, y) return tomtom.marked[mapID .. ":" .. x .. ":" .. y] == true end
        SetG("TomTom", TT(tomtom))
        if opts.oldTomTom then _G.C_AddOns.GetAddOnMetadata = function() return "v4.3.12" end end
    else
        SetG("TomTom", nil)
    end

    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua")
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local settings, charData, printed, specs = {}, {}, {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    if opts.provider then ns.GetSettings("Guidance").provider = opts.provider end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.Print = function(msg) printed[#printed + 1] = msg end
    ns.RegisterFeature = function(spec) specs[#specs + 1] = spec end
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    local hubfx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install()
    local route = { active = false, planned = {} }
    ns.RoutePlanner = {
        Ready = function() return opts.planner ~= false end,
        Active = function() return route.active end,
        RegisterSource = function() end,
    }
    ns.RouteTravel = { PlayerContinent = function()
        if game.inInstance then return nil, true end
        local zone = ns.Data.Books and ns.Data.Books.zones[game.mapID]
        return zone and zone.continent, false
    end }
    for _, f in ipairs(FEATURE) do addon("Features/Books/" .. f .. ".lua") end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end

    local B = ns.Books
    B.Plan = function(scope) route.planned[#route.planned + 1] = scope end
    local shows = {}
    local realShow = ns.Waypoints.Show
    ns.Waypoints.Show = function(point, title, o)
        shows[#shows + 1] = { point = point, title = title, opts = o }
    end
    local adds = {}
    local realAddAll = ns.Waypoints.AddAll
    ns.Waypoints.AddAll = function(targets, key, onDone)
        adds[#adds + 1] = { targets = targets, key = key }
        return realAddAll(targets, key, onDone)
    end

    ns.RegisterSlashCommand = function() end
    for _, spec in ipairs(specs) do if spec.key == "Books" then spec.enable() end end
    hubfx.Register(B.HubSection, "Books")
    hubfx.Probe()
    hubfx.Other()
    assert(hubfx.Open("books") and #errors == 0, "books_window_fixture: the Books section did not open: " .. table.concat(errors, "; "))
    for _, fn in ipairs(looks) do fn() end
    local win = B.window

    local fixture = { errors = errors, win = win, hub = hubfx.Frame(), hubfx = hubfx, B = B, ns = ns, env = env, game = game, tomtom = tomtom, route = route, shows = shows, adds = adds,
        settings = settings, printed = printed, charData = charData, skinned = opts.skinned == true }
    function fixture.Refresh()
        local fresh = { Plain = ns.Plain, UI = ns.UI }
        assert(loadfile("Core/Waypoints.lua"))("KlausisLittleHelpers", fresh)
        ns.Waypoints.MapKnown = fresh.Waypoints.MapKnown
        return B.Rebuild(true)
    end
    function fixture.Book(name)
        for _, book in ipairs(ns.Data.Books.list) do
            if book.name == name then return book end
        end
    end
    function fixture.Row(name)
        for _, row in ipairs(win.rows) do
            if row.book.name == name or (row.book.quest == (fixture.Book(name) or {}).quest) then return row end
        end
    end
    function fixture.Live()
        local out = {}
        for _, book in ipairs(ns.Data.Books.list) do
            if not book.notLive then out[#out + 1] = book end
        end
        return out
    end
    function fixture.Mixed(open)
        local live = fixture.Live()
        game.completed[live[1].quest] = true
        game.inLog[live[2].quest] = true; game.complete[live[2].quest] = true
        game.counts[live[3].item] = 1
        B.Rebuild()
        env.Fire(fixture.Row(open or "Secrets of the Dreamers"), "OnClick")
    end
    function fixture.AllHidden()
        for _, book in ipairs(fixture.Live()) do game.completed[book.quest] = true end
        game.inLog, game.counts = {}, {}
        B.View().hideDone = true
        B.Rebuild()
    end
    function fixture.Done()
        eq(#errors, 0, "books_window_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        ns.Waypoints.Show, ns.Waypoints.AddAll = realShow, realAddAll
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    return fixture
end
