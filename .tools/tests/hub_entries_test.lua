local Guard = setfenv(assert(loadfile(".tools/tests/hub_contract_guard.lua")), getfenv(1))()

do
    local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
    local R, spec = S.R, S.spec
    local hub = spec.hub
    Guard(hub)
    eq(hub.section, R.HubSection, "the Rep Finder keeps its section"); eq(hub.section.icon, "hubReputation")
    eq(spec.help, "Open with /klh rep, a key binding or the Reputation page of Klausi's Little Helpers (/klh). Click a faction to see its quests, and a quest to see what it needs. The map pin marks its NPC; the pin above the list marks the NPCs of every quest you can pick up.")

    R.window = nil
    eq(hub.today(), nil, "no page, no lines")
    eq(hub.helper.state(), "Open Reputation to count quests", "no page: the instruction, never a claim")
    R.window = {}
    eq(hub.today(), nil, "no model, no lines"); eq(hub.helper.state(), "Open Reputation to count quests")

    local function Faction(id, name, available) return { available = available, faction = { id = id, name = name } } end
    local factions = { Faction(529, "Argent Dawn", 3), Faction(576, "Timbermaw Hold", 0), Faction(609, "Cenarion Circle", 2),
        Faction(21, "Booty Bay", 5), Faction(87, "Bloodsail Buccaneers", 1) }
    R.window.model = { available = 11, factions = factions, byId = {} }
    local lines = hub.today()
    eq(#lines, 1, "one line, starred factions have their own panel")
    eq(lines[1].text, "Reputation quests"); eq(lines[1].detail, "Most: Booty Bay (5), Argent Dawn (3)"); eq(lines[1].value, "11")
    eq(lines[1].section, "reputation"); eq(lines[1].target, nil); eq(lines[1].color, nil)
    eq(hub.helper.state(), "11 to pick up")

    R.window.model.available = 1
    eq(hub.today()[1].value, "1")
    R.window.model.available = 0
    eq(hub.today(), nil, "nothing to pick up, no lines")
    eq(hub.helper.state(), nil)
    R.window = nil
    S.Restore()
end

do
    ns = { Data = { Writs = { { questID = 700 } } }, UI = { Plural = function(n, one, many) return n == 1 and one or many:format(n) end } }
    addon("Core/Plain.lua")
    local specs = {}
    ns.RegisterFeature = function(spec) specs[spec.key] = spec end
    local active, legs, calls, planned = false, 0, {}, nil
    ns.RoutePlanner = {
        RegisterSource = function() end, Init = function() end,
        Active = function() return active end, LegCount = function() return legs end,
        Ready = function() return true end,
        Abort = function() calls[#calls + 1] = "abort" end, ConfirmStop = function() calls[#calls + 1] = "confirm" end, ShowWindow = function() calls[#calls + 1] = "show" end,
        Sources = function() return { { key = "quests" }, { key = "writs" } } end,
        PlanSources = function(keys) planned = keys end,
        AddSources = function(keys) planned = keys end,
    }
    ns.GetSettings = function() return {} end
    local printed = {}
    ns.Print = function(msg) printed[#printed + 1] = msg end
    local log = { { questID = 0, isHeader = true }, { questID = 1 }, { questID = 2 }, { questID = 3 }, { questID = 4 }, { questID = 700 } }
    local complete = { [1] = true, [2] = true, [3] = true, [700] = true }
    _G.C_QuestLog = {
        GetNumQuestLogEntries = function() return #log end,
        GetInfo = function(i) return log[i] end,
        IsComplete = function(id) return complete[id] or false end,
        GetLogIndexForQuestID = function() return nil end,
    }
    local questieCalls = 0
    local function Questie() questieCalls = questieCalls + 1 end
    local api = {}
    for _, name in ipairs({ "QuestieDB", "ZoneDB", "DistanceUtils", "HBD" }) do
        api[name] = setmetatable({}, { __index = function() return Questie end })
    end
    for _, pair in ipairs({ { "QuestieDB", "IsComplete" }, { "QuestieDB", "GetQuest" }, { "DistanceUtils", "GetNearestFinisherOrStarter" },
        { "ZoneDB", "GetUiMapIdByAreaId" }, { "HBD", "GetPlayerWorldPosition" }, { "HBD", "GetZoneCoordinatesFromWorld" },
        { "HBD", "GetWorldCoordinatesFromZone" }, { "HBD", "GetAllMapIDs" } }) do
        api[pair[1]][pair[2]] = Questie
    end
    _G.QuestieLoader = { ImportModule = function(_, name) return api[name] end }
    _G.WorldMapFrame = { HookScript = function() end, IsShown = function() return false end }
    addon("Features/TurnInRoute/RouteMix.lua")
    ns.RouteState = ns.RouteState or { Meta = function() return { keys = {} } end }
    addon("Features/TurnInRoute/RoutePage.lua")
    addon("Features/TurnInRoute/RouteProgress.lua")
    addon("Features/TurnInRoute/TurnInRouteSources.lua")
    addon("Features/TurnInRoute/TurnInRoute.lua")
    local spec = specs.TurnInRoute
    local hub = spec.hub
    Guard(hub)

    local lines = hub.today()
    eq(#lines, 1); eq(lines[1].text, "Quest turn-ins"); eq(lines[1].value, "3", "writ quests are not counted"); eq(lines[1].section, "route")
    complete[2], complete[3] = nil, nil
    eq(hub.today()[1].value, "1")
    complete[1] = nil
    eq(hub.today(), nil, "nothing ready, no lines")
    eq(questieCalls, 0, "reading the log never asks Questie")

    eq(hub.running(), nil, "no route, nothing running"); eq(hub.helper.state(), nil)
    eq(hub.helper.running(), false)
    legs, active = 4, true
    local entry = hub.running()
    eq(entry.text, "Route"); eq(entry.detail, "4 stops left"); eq(entry.icon, "hubRoute"); eq(entry.section, "route")
    eq(hub.helper.state(), "4 stops"); eq(hub.helper.running(), true)
    legs = 1
    eq(hub.running().detail, "1 stop left"); eq(hub.helper.state(), "1 stop")

    hub.helper.toggle()
    eq(calls[1], "confirm", "Stop asks first"); eq(planned, nil)
    eq(hub.helper.open, nil, "Open is the section's default")
    eq(hub.section, ns.RoutePage.HubSection, "the Route page is the entry's section"); eq(hub.section.id, "route"); eq(hub.section.icon, "hubRoute")
    active, legs = false, 0
    local frames, timers, walks = {}, {}, 0
    _G.CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:SetScript(name, fn) self[name] = fn end
        frames[#frames + 1] = f
        return f
    end
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local function RunTimers()
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
    end
    spec.enable()
    hub.helper.toggle()
    eq(#planned, 2, "Start plans every source")
    eq(#calls, 1, "Start neither touches the window nor aborts again")
    eq(questieCalls, 0, "no Questie call from the hub entry")

    local countEntries = _G.C_QuestLog.GetNumQuestLogEntries
    _G.C_QuestLog.GetNumQuestLogEntries = function() walks = walks + 1; return countEntries() end
    spec.enable()
    eq(#frames, 1, "enable twice keeps one quest log watcher frame")
    local frame = frames[1]
    ok(frame.events.QUEST_LOG_UPDATE, "the log change event is watched")
    local shown, refreshes = false, 0
    ns.Hub = { IsShown = function() return shown end, Refresh = function() refreshes = refreshes + 1 end }
    walks = 0
    frame.OnEvent(frame, "QUEST_LOG_UPDATE"); RunTimers()
    eq(walks, 0, "a hidden hub walks no log"); eq(#timers, 0, "and queues nothing"); eq(refreshes, 0)
    shown = true
    hub.today()
    frame.OnEvent(frame, "QUEST_LOG_UPDATE"); frame.OnEvent(frame, "QUEST_LOG_UPDATE")
    eq(#timers, 1, "a burst queues one check")
    RunTimers()
    eq(refreshes, 0, "an unchanged count does not refresh")
    complete[1] = true
    frame.OnEvent(frame, "QUEST_LOG_UPDATE"); RunTimers()
    eq(refreshes, 1, "a changed count refreshes once")
    frame.OnEvent(frame, "QUEST_LOG_UPDATE"); RunTimers()
    eq(refreshes, 1, "and the new count is remembered")
    ok(frame.events.BAG_UPDATE_DELAYED, "bag changes are watched for the writ count")
    local bag = {}
    ns.Data.Writs = { { writID = 10, itemID = 11, questID = 500, name = "W", npc = "N", mapID = 1, x = 1, y = 1 } }
    ns.WritState = { BagCounts = function() return bag end }
    frame.OnEvent(frame, "BAG_UPDATE_DELAYED"); RunTimers()
    eq(refreshes, 1, "the first reading of the writ count refreshes nothing")
    bag[10], bag[11] = 1, 1
    frame.OnEvent(frame, "BAG_UPDATE_DELAYED"); RunTimers()
    eq(refreshes, 2, "a writ arriving in the bags refreshes the hub")
    ns.Hub = nil
    _G.QuestieLoader, _G.WorldMapFrame, _G.C_QuestLog, _G.CreateFrame, _G.C_Timer = nil, nil, nil, nil, nil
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
                { quest = 3, item = 103, name = "Book C", notLive = true, spots = {} },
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
    local timers = {}
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local function RunTimers()
        local due = timers
        timers = {}
        for _, fn in ipairs(due) do fn() end
    end
    local frames = {}
    _G.CreateFrame = function()
        local f = { events = {} }
        function f:RegisterEvent(e) self.events[e] = true end
        function f:SetScript(name, fn) self[name] = fn end
        frames[#frames + 1] = f
        return f
    end
    local specs = {}
    ns.RegisterFeature = function(spec) specs[spec.key] = spec end
    ns.RegisterSlashCommand = function() end
    ns.Print = function() end
    ns.RoutePlanner = { RegisterSource = function() end, Active = function() return false end, Ready = function() return true end }
    ns.RouteState = { Meta = function() return { keys = {} } end }
    local questieCalls = 0
    ns.QuestieReady = function() questieCalls = questieCalls + 1; return false end
    local hubShown, refreshes = false, 0
    ns.Hub = { IsShown = function() return hubShown end, Refresh = function() refreshes = refreshes + 1 end }
    addon("Features/Books/Logic.lua")
    addon("Features/Books/Route.lua")
    addon("Features/Books/Books.lua")
    local spec = specs.Books
    local hub = spec.hub
    Guard(hub)
    eq(spec.help, "Open with /klh books, a key binding or Open on the Helpers page. The pin on a book marks it; the pin above the list marks every book you still need. Route plans the fastest way to them on this continent or on all.")
    spec.enable()

    local function Event()
        frames[1].OnEvent(frames[1], "QUEST_LOG_UPDATE")
        RunTimers()
    end
    eq(hub.today(), nil, "nothing found, no lines")
    eq(hub.helper.state(), "2 to find", "the live books not found yet, not the rail's handed/total")

    logIndex[1], complete[1], logIndex[2], complete[2] = 1, true, 2, true
    Event()
    eq(refreshes, 0, "a hidden hub is not refreshed")
    local lines = hub.today()
    eq(#lines, 1); eq(lines[1].text, "Library Books"); eq(lines[1].detail, "2 ready to hand in"); eq(lines[1].value, "2"); eq(lines[1].section, "books")

    hubShown = true
    completed[1], logIndex[1], complete[1] = true, nil, nil
    Event()
    eq(refreshes, 1, "a shown hub is refreshed when the progress changed")
    Event()
    eq(refreshes, 1, "and not when nothing changed")
    lines = hub.today()
    eq(#lines, 1); eq(lines[1].detail, "1 ready to hand in / Reward ready: Friend"); eq(lines[1].value, "1"); eq(lines[1].color, nil)
    eq(hub.helper.state(), "Every book is found.", "one handed in, one in the log")

    completed[900] = true
    completed[2], logIndex[2], complete[2] = true, nil, nil
    Event()
    eq(refreshes, 2)
    eq(hub.today(), nil, "a reward behind a level gate shows no line")
    eq(hub.helper.state(), "Every book is handed in.")
    level = 40
    Event()
    eq(hub.today()[1].detail, "Reward ready: Scholar", "the line shows once the level allows it")
    hubShown = false
    completed[901] = true
    Event()
    hubShown = true
    local before = refreshes
    eq(hub.today(), nil, "a redraw after the closed hub's events reads the new progress")
    Event()
    eq(refreshes, before, "a flush with unchanged facts after that redraw refreshes nothing")
    eq(questieCalls, 0, "the hub entry never asks Questie")
    _G.C_QuestLog, _G.C_Item, _G.UnitLevel, _G.C_Timer, _G.CreateFrame = nil, nil, nil, nil, nil
end

do
    ns = { Data = {} }
    addon("Core/Core.lua")
    ns.IS_FOREVER = false
    ns.IsRunning = function() return true end
    local printed = {}
    ns.Print = function(msg) printed[#printed + 1] = msg end
    addon("Core/Hub/Contract.lua"); addon("Core/Hub/Hub.lua"); addon("Core/Hub/Helpers.lua")
    ns.EnableFailed = function() return false end
    ns.AddonLoaded = function() return true end
    local keys = {}
    for key in pairs(ns.FEATURE_CLIENTS) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do ns.RegisterFeature({ key = key, title = key, enable = function() end }) end
    local loaded = {}
    for key in pairs(ns.features) do loaded[#loaded + 1] = key end
    table.sort(loaded)
    eq(table.concat(loaded, ","), "BossNotes,FarmTracker,IconSearch,LayerPrompt,MailKeep,MinimapButton,QuestieRXPSync,SoulstoneReminder,TustUIXPBar",
        "retail loads nine features")
    local rows = {}
    for _, group in ipairs(ns.HubHelpers.Groups()) do
        for _, row in ipairs(group.rows) do rows[#rows + 1] = row.key end
    end
    table.sort(rows)
    eq(table.concat(rows, ","), "", "features without actions are not listed")
    eq(#printed, 0, "no developer error")
end
