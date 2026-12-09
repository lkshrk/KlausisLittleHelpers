local Guard = setfenv(assert(loadfile(".tools/tests/hub_contract_guard.lua")), getfenv(1))()

do
    local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
    local R, hub = S.R, S.spec.hub
    Guard(hub)
    local function Faction(id, name, available) return { available = available, faction = { id = id, name = name } } end
    R.window = { IsShown = function() return false end, Render = function() end, model = { available = 7, factions = { Faction(1, "Zandalar Tribe", 0), Faction(2, "Argent Dawn", 2), Faction(3, "Timbermaw Hold", 5) }, byId = {} } }
    local lines = hub.today()
    eq(#lines, 1, "one line, starred factions are in the panel")
    local line = lines[1]
    eq(line.text, "Reputation quests"); eq(line.detail, "Most: Timbermaw Hold (5), Argent Dawn (2)"); eq(line.value, "7")
    eq(line.icon, "hubReputation"); eq(line.section, "reputation"); eq(line.color, nil); eq(line.target, nil)
    R.window.model.factions[1].available = 9
    eq(hub.today()[1].detail, "Most: Zandalar Tribe (9), Timbermaw Hold (5)", "the two factions with most")
    R.window.model.factions = { Faction(3, "Timbermaw Hold", 1) }
    R.window.model.available = 1
    eq(hub.today()[1].detail, "Most: Timbermaw Hold (1)", "a single faction")
    R.window.model.available = 0
    eq(hub.today(), nil, "nothing to pick up, no line")
    R.window.model.available = 1
    R.outdated = true
    eq(hub.today()[1].value, "1", "an outdated model keeps its line until the rebuild lands")
    R.outdated = false
    R.window = nil
    S.Restore()
end

do
    ns = { Data = { Writs = { { questID = 700 } } }, UI = { Plural = function(n, one, many) return n == 1 and one or many:format(n) end, Minutes = function(m) return m < 60 and m .. " min" or ("%dh %02dm"):format(math.floor(m / 60), m % 60) end } }
    addon("Core/Plain.lua")
    local specs = {}
    ns.RegisterFeature = function(spec) specs[spec.key] = spec end
    local legs, added = {}, {}
    local planner = { ready = true }
    ns.RoutePlanner = {
        RegisterSource = function() end, Init = function() end,
        Active = function() return #legs > 0 end,
        LegCount = function()
            local n = 0
            for _, leg in ipairs(legs) do if not leg.done then n = n + 1 end end
            return n
        end,
        Ready = function() return planner.ready end,
        Sources = function() return { { key = "quests" }, { key = "writs" } } end,
        AddSources = function(keys) added[#added + 1] = keys end,
        Abort = function() end,
    }
    ns.RouteState = { legs = legs, Meta = function() return { keys = {} } end }
    ns.GetSettings = function() return {} end
    local quests = { "Q1", "Q2", "Q3" }
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() return #quests + 1 end,
        GetInfo = function(i)
            if i == 1 then return { questID = 0, isHeader = true } end
            return { questID = i, title = quests[i - 1] }
        end,
        IsComplete = function() return true end,
        GetLogIndexForQuestID = function() end,
    }
    _G.QuestieLoader = { ImportModule = function() return setmetatable({}, { __index = function() return function() end end }) end }
    _G.WorldMapFrame = { HookScript = function() end, IsShown = function() return false end }
    addon("Features/TurnInRoute/RouteMix.lua")
    addon("Features/TurnInRoute/RoutePage.lua")
    addon("Features/TurnInRoute/RouteProgress.lua")
    addon("Features/TurnInRoute/TurnInRouteSources.lua")
    addon("Features/TurnInRoute/TurnInRoute.lua")
    local hub = specs.TurnInRoute.hub
    Guard(hub)
    specs.TurnInRoute.enable()

    local line = hub.today()[1]
    eq(line.text, "Quest turn-ins"); eq(line.detail, "Q1, Q2 and 1 more"); eq(line.value, "3"); eq(line.icon, "questActive", "the quest turn-in icon, as in the mock"); eq(line.section, "route")
    eq(line.color, nil)
    eq(line.action.icon, "add"); eq(line.action.verb, "Add to the route"); eq(line.action.detail, "Routes every quest ready to turn in.")
    line.action.run(); eq(added[1][1], "quests"); eq(#added[1], 1, "only the quests source")
    quests = { "Q1" }; eq(hub.today()[1].detail, "Q1"); eq(hub.today()[1].value, "1")
    quests = { "Q1", "Q2" }; eq(hub.today()[1].detail, "Q1, Q2")
    planner.ready = false; eq(hub.today()[1].action, nil, "no planner, no action")
    local realSecret = _G.issecretvalue
    _G.issecretvalue = function(v) return v == "SECRET" end
    quests = { "SECRET", "SECRET", "SECRET" }
    eq(hub.today()[1].detail, nil, "no readable title, no detail"); eq(hub.today()[1].value, "3")
    quests = { "SECRET", "Q2", "Q3" }
    eq(hub.today()[1].detail, "Q2, Q3 and 1 more", "the count still includes the unreadable title")
    quests = { "SECRET", "Q2" }
    eq(hub.today()[1].detail, "Q2 and 1 more")
    _G.issecretvalue = realSecret
    quests = {}; eq(hub.today(), nil, "nothing ready, no line")
    eq(hub.helper.hint, "Plan one on the Route page.")

    eq(hub.running(), nil, "no route, nothing running")
    legs[1] = { number = 1, done = true, time = 60, stop = { name = "A" } }
    legs[2] = { number = 2, time = 120, stop = { name = "B" } }
    legs[3] = { number = 3, time = 300, stop = { name = "C" } }
    local run = hub.running()
    eq(run.text, "Route"); eq(run.detail, "2 stops left"); eq(run.icon, "hubRoute"); eq(run.section, "route"); eq(run.value, "7 min")
    legs[3].time = 0
    for m, want in pairs({ [59] = "59 min", [60] = "1h 00m", [65] = "1h 05m", [125] = "2h 05m" }) do
        legs[2].time = m * 60
        eq(hub.running().value, want, m .. " minutes")
    end
    legs[3].time = nil
    run = hub.running()
    eq(run.value, nil, "no leg time, no minutes"); eq(run.pause, nil); eq(run.stop, nil)
    _G.C_QuestLog, _G.QuestieLoader, _G.WorldMapFrame = nil, nil, nil
end

do
    ns = { Data = {
        Books = {
            continents = { [1415] = "Eastern Kingdoms" },
            zones = { [10] = { name = "Westfall", continent = 1415 } },
            milestones = { { books = 1, quest = 900, name = "Friend" }, { books = 2, quest = 901, name = "Scholar", level = 40 } },
            list = {
                { quest = 1, item = 101, name = "Book A", spots = { { mapID = 10, x = 0.1, y = 0.1 } } },
                { quest = 2, item = 102, name = "Book B", spots = { { mapID = 10, x = 0.2, y = 0.2 } } },
            },
        },
    }, UI = { Plural = function(n, one, many) return n == 1 and one or many:format(n) end, Style = { SEP = " / " } } }
    addon("Core/Plain.lua")
    local completed, logIndex, complete, level = {}, {}, {}, 30
    _G.C_QuestLog = {
        IsQuestFlaggedCompleted = function(q) return completed[q] or false end,
        GetLogIndexForQuestID = function(q) return logIndex[q] end,
        IsComplete = function(q) return complete[q] or false end,
    }
    _G.C_Item = { GetItemCount = function() return 0 end, GetItemNameByID = function() end }
    _G.UnitLevel = function() return level end
    _G.C_Timer = { After = function() end }
    _G.CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent() end
        function f:SetScript() end
        return f
    end
    local specs = {}
    ns.RegisterFeature = function(spec) specs[spec.key] = spec end
    ns.RegisterSlashCommand = function() end
    ns.Print = function() end
    ns.RoutePlanner = { RegisterSource = function() end, Active = function() return false end, Ready = function() return true end }
    ns.RouteState = { Meta = function() return { keys = {} } end }
    ns.QuestieReady = function() return false end
    ns.Hub = { IsShown = function() return false end, Refresh = function() end }
    addon("Features/Books/Logic.lua")
    addon("Features/Books/Route.lua")
    addon("Features/Books/Books.lua")
    local hub = specs.Books.hub
    Guard(hub)
    specs.Books.enable()
    logIndex[1], complete[1], logIndex[2], complete[2] = 1, true, 2, true
    ns.Books.Rebuild(true)
    local line = hub.today()[1]
    eq(line.text, "Library Books"); eq(line.detail, "2 ready to hand in"); eq(line.value, "2"); eq(line.icon, "hubBooks"); eq(line.section, "books"); eq(line.color, nil)
    completed[1], logIndex[1], complete[1] = true, nil, nil
    ns.Books.Rebuild(true)
    line = hub.today()[1]
    eq(line.detail, "1 ready to hand in" .. " / " .. "Reward ready: Friend"); eq(line.value, "1")
    completed[900], completed[2], logIndex[2], complete[2] = true, true, nil, nil
    ns.Books.Rebuild(true)
    eq(hub.today(), nil, "a reward behind a level gate and nothing to hand in, no line")
    level = 40
    ns.Books.Rebuild(true)
    line = hub.today()[1]
    eq(line.detail, "Reward ready: Scholar"); eq(line.value, nil, "nothing to hand in, no value")
    _G.C_QuestLog, _G.C_Item, _G.UnitLevel, _G.C_Timer, _G.CreateFrame = nil, nil, nil, nil, nil
end
