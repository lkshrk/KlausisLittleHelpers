local TT = dofile(".tools/tests/tomtom_stub.lua")
local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ProgressBar", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "Section", "RequirementLine", "Window" }
local FEATURE = { "Logic/Standing", "Logic/Grouping", "State", "Givers", "Map", "Vendors", "MapMarks", "UI/Style", "UI/Crest", "UI/TopFrame", "UI/FactionRow",
    "UI/SearchBox", "UI/FilterButton", "UI/Overview", "UI/QuestRow", "UI/StepRow", "UI/QuestList", "UI/ItemEntry",
    "UI/DetailBody", "UI/DetailMapButton", "UI/DetailPage", "UI/VendorLine", "UI/RewardsPage", "UI/FactionPage", "UI/Window" }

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
    local fm = { faction = { id = 576, name = "Timbermaw Hold", home = "Felwood", group = "classic", icon = "i",
        note = "Kill furbolgs in Felwood and Winterspring, then hand in their beads and feathers at Timbermaw Hold" }, upcoming = "Soon.",
        standing = { label = "Neutral", reaction = 4, cur = 1969, max = 3000 }, next = { standing = "Friendly", items = { "Pattern" } },
        recs = { [100] = a, [101] = b, [102] = c, [103] = d }, total = 4, done = 0, available = 1, open = 1, repNow = 100, discovered = true,
        rewards = { [4] = { 12 }, [5] = { 10, 11 } },
        groups = { zones = { { name = "Felwood", quests = { a, b } } }, repeatable = { c }, later = { d } } }
    local other = { faction = { id = 529, name = "Argent Dawn", group = "classic", icon = "i" }, standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 },
        total = 0, done = 0, available = 0, open = 0, repNow = 0, discovered = false, groups = { zones = {}, repeatable = {}, later = {} } }
    local exalted = { faction = { id = 270, name = "Zandalar Tribe", group = "cities", icon = "i" }, standing = { label = "Exalted", reaction = 8, cur = 999, max = 999 },
        total = 1, done = 1, available = 0, open = 0, repNow = 0, discovered = true, allDone = true, groups = { zones = {}, repeatable = {}, later = {} } }
    local model = { factions = { fm, other, exalted }, byId = { [576] = fm, [529] = other, [270] = exalted }, available = 1 }
    return model, fm, a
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
    addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/QuestItemCounts.lua")
    for _, f in ipairs(FEATURE) do addon("Features/RepFinder/" .. f .. ".lua") end
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end

    local R = ns.RepFinder
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or { collapsed = {} }; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    SetG("TomTom", TT({ AddWaypoint = function() end }))
    SetG("C_Map", { GetMapInfo = function(id) return { mapID = id, name = "Map " .. id } end })
    R.RewardItems = { Get = function(id) return "Reward " .. id, 123, 3 end, Retry = function() end, Failed = function() return false end }
    ns.Data.RepRewardVendors = { [576] = { { npc = 11557, name = "Meilosh" }, { npc = 2, name = "Nowhere" } } }
    SetG("UnitFactionGroup", function() return "Alliance" end)
    R.LocateNpc = function(id, name)
        if id == 11557 then return { name = name, npcId = id, mapID = 1448, x = 0.656, y = 0.028, zone = "Felwood" } end
        return { name = name, npcId = id }
    end
    ns.Data.RepRewardCosts = { [576] = { [10] = { { kind = "money", amount = 12345 } }, [11] = { { kind = "item", id = 5, amount = 2 } } } }

    local win = R.UI.CreateWindow()
    local model, fm, a = Model()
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

    local fixture = { win = win, model = model, fm = fm, rec = a, R = R, env = env, ns = ns, skinned = opts.skinned == true }
    function fixture.Done()
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    return fixture
end
