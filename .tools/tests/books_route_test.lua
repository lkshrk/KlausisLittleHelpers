addon("Features/Books/Logic.lua")
addon("Features/Books/Route.lua")
local B = ns.Books
ok(B and B.RegisterRoutes, "Route.lua loads without the planner")
B.RegisterRoutes()

ns.Data.Books = {
    zones = { [10] = { name = "Westfall", continent = 1415 }, [20] = { name = "Barrens", continent = 1414 }, [30] = { name = "Elwynn", continent = 1415 } },
    list = {
        { quest = 1, item = 101, name = "Book A", spots = { { mapID = 10, x = 0.1, y = 0.1 } } },
        { quest = 2, item = 102, name = "Book B", spots = { { mapID = 20, x = 0.2, y = 0.2 } } },
        { quest = 3, item = 103, name = "Book C", spots = { { mapID = 30, x = 0.3, y = 0.3 } } },
        { quest = 4, item = 104, name = "Book D", spots = { { mapID = 10, x = 0.4, y = 0.4 } } },
    },
}
local states = { [1] = "missing", [2] = "missing", [3] = "missing", [4] = "missing" }
local continent, unknownMap = 1415, {}
B.Continent = function() return continent end
B.States = function() return states end
B.MapKnown = function(mapID) return not unknownMap[mapID] end

local registered, registrations = {}, {}
local planned, stopped, active, ready = {}, {}, false, true
local meta = {}
ns.RouteState = { Meta = function() return meta end }
ns.RoutePlanner = {
    RegisterSource = function(key, spec) registered[key] = spec; registrations[key] = (registrations[key] or 0) + 1 end,
    Ready = function() return ready end,
    Active = function() return active end,
    StopDone = function(quest) stopped[#stopped + 1] = quest end,
    PlanSources = function(keys, settings, done, getter) planned[#planned + 1] = { keys = keys, settings = settings, done = done, getter = getter } end,
}
B.RegisterRoutes()
for _, key in ipairs({ "books-here", "books-all" }) do
    local spec = registered[key]
    ok(spec, key .. " registered")
    eq(spec.hidden, true); eq(spec.refresh, true); eq(spec.questLog, nil); eq(spec.verb, "Pick up"); eq(spec.windowTitle, "Book Route"); eq(spec.stopIcon, "loreBook", "book stops show the book icon")
    eq(spec.noun[1], "book"); eq(spec.noun[2], "books")
    eq(spec.refreshTip, "Route the books you still need again.")
    eq(spec.finishedText, "Refresh routes the books you still need.")
    ok(type(spec.title) == "string", key .. " has a title")
end
eq(registered["books-all"].empty, "Every book is found.")
eq(registered["books-here"].empty, "No books left to find on this continent. Route all continents for the rest.")
ok(registered["books-here"].title ~= registered["books-all"].title, "the two sources read apart")
eq(registrations["books-here"], 1); eq(registrations["books-all"], 1, "one registration per key and call")

local function Quests(stops)
    local ids = {}
    for _, stop in ipairs(stops) do ids[#ids + 1] = stop.questIds[1] end
    table.sort(ids)
    return table.concat(ids, ",")
end
local stops, unknown = registered["books-here"].collect()
eq(Quests(stops), "1,3,4", "this continent keeps its own books"); eq(unknown, 0)
stops = registered["books-all"].collect()
eq(Quests(stops), "1,2,3,4", "all continents keeps every book")
states[4] = "inBags"
unknownMap[30] = true
stops, unknown = registered["books-here"].collect()
eq(Quests(stops), "1", "found books and unknown maps leave the route"); eq(unknown, 1, "an unknown map counts as unknown")
continent = nil
stops, unknown = registered["books-here"].collect()
eq(#stops, 0, "no continent, no stops here"); eq(unknown, 0)
eq(#registered["books-all"].collect(), 2, "all continents works without a continent")
states[4], unknownMap[30], continent = "missing", nil, 1415
B.NamedBooks = function()
    local named = {}
    for i, book in ipairs(ns.Data.Books.list) do
        local copy = {}
        for k, v in pairs(book) do copy[k] = v end
        copy.name = "Client " .. book.name
        named[i] = copy
    end
    return named
end
stops = registered["books-all"].collect()
eq(stops[1].name, "Client Book A", "route stops carry the client's book names")
eq(stops[1].quests[1], "Client Book A")
B.NamedBooks = nil

states = { [1] = "done", [2] = "inLog", [3] = "inBags", [4] = "missing", [5] = "notLive" }
for _, key in ipairs({ "books-here", "books-all" }) do
    local done = registered[key].done
    eq(done(1), true, "handed in"); eq(done(2), true, "in the log"); eq(done(3), true, "in the bags")
    eq(done(4), false, "missing"); eq(done(5), false, "not live"); eq(done(99), false, "unknown quest")
end

local good, reason = B.CanRoute()
eq(good, true); eq(reason, nil)
ready = false
good, reason = B.CanRoute()
eq(good, false); eq(reason, "Needs the Turn-in Route, which needs Questie.")
ready = true
local planner = ns.RoutePlanner
ns.RoutePlanner = nil
good, reason = B.CanRoute()
eq(good, false, "no planner, no route"); eq(reason, "Needs the Turn-in Route, which needs Questie.")
ok(pcall(B.SyncRoute, { 1 }), "sync without the planner does nothing")
ns.RoutePlanner = planner

local profile = {}
local printed = {}
ns.GetSettings = function(key) if key == "Guidance" then return {} end eq(key, "TurnInRoute"); return profile end
ns.Print = function(message) printed[#printed + 1] = message end
local deferred = {}
ns.UI = { Defer = function(key, fn) deferred[#deferred + 1] = { key = key, fn = fn } end }
B.Plan("here")
eq(#planned, 0, "in combat the route waits")
eq(#deferred, 1); eq(deferred[1].key, "KLH_BooksRoute")
deferred[1].fn()
eq(#planned, 1, "after combat it plans once")
eq(table.concat(planned[1].keys, ","), "books-here"); eq(planned[1].settings, profile); eq(planned[1].getter(), profile)
planned[1].done("Routed.")
eq(printed[1], "Routed.")
deferred, printed = {}, {}
B.Plan("all")
ready = false
deferred[1].fn()
eq(#planned, 1, "a route that became impossible during combat plans nothing")
eq(#printed, 1); eq(printed[1], "Needs the Turn-in Route, which needs Questie.", "and says why")
ready = true
ns.UI = { Defer = function(_, fn) fn() end }
B.Plan("all")
eq(#planned, 2); eq(table.concat(planned[2].keys, ","), "books-all")

active, meta = false, { keys = { "books-all" } }
B.SyncRoute({ 1, 2 })
eq(#stopped, 0, "no active route, no change")
active = true
for _, keys in ipairs({ { "questie" }, { "books-all", "questie" }, {} }) do
    meta = { keys = keys }
    B.SyncRoute({ 1, 2 })
end
meta = {}
B.SyncRoute({ 1, 2 })
eq(#stopped, 0, "other routes are left alone")
for _, key in ipairs({ "books-here", "books-all" }) do
    meta = { keys = { key } }
    stopped = {}
    B.SyncRoute({ 1, 2 })
    eq(table.concat(stopped, ","), "1,2", "a books route drops each found book once")
    ok(B.RouteActive(), key .. " is a books route")
end
B.SyncRoute({})
eq(#stopped, 2, "nothing found, nothing dropped")
ok(pcall(B.SyncRoute, nil), "no found list does not error")
eq(#stopped, 2, "and drops nothing")
active = false
ok(not B.RouteActive(), "an idle planner has no books route")
ns.RouteState, ns.RoutePlanner, ns.UI = nil, nil, nil

local charStore = {}
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
local RP = ns.RoutePlanner
local frame = { RegisterEvent = function() end, SetScript = function() end }
local saved = {}
for k, v in pairs({
    IsInInstance = function() return false end, TomTom = false, WorldMapFrame = { IsShown = function() return false end },
    C_Timer = { After = function() end }, CreateFrame = function() return frame end, hooksecurefunc = function() end,
    CopyTable = function(t) local copy = {} for k2, v2 in pairs(t) do copy[k2] = v2 end return copy end,
    wipe = function(t) for k2 in pairs(t) do t[k2] = nil end return t end,
    C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() return nil end },
}) do
    saved[k] = rawget(_G, k); _G[k] = v
end
_G.TomTom = nil
local titles = {}
ns.RouteWindow.Create = function()
    return { Render = function() end, SetTitle = function(_, text) titles[#titles + 1] = text end, Show = function() end, Hide = function() end }
end
RP.Init({ hbd = { GetPlayerWorldPosition = function() return nil end } })
B.RegisterRoutes()
local FIELDS = { "key", "title", "order", "hidden", "refresh", "verb", "windowTitle", "empty", "refreshTip", "finishedText", "stopIcon" }
local function Snap(key)
    local source, out = ns.RouteSources.Get(key), {}
    for _, field in ipairs(FIELDS) do out[#out + 1] = tostring(source[field]) end
    out[#out + 1] = table.concat(source.noun, "/")
    out[#out + 1] = type(source.collect) .. type(source.done)
    return table.concat(out, "|")
end
local before = { Snap("books-here"), Snap("books-all") }
B.RegisterRoutes()
eq(Snap("books-here"), before[1], "registering again keeps books-here as it was")
eq(Snap("books-all"), before[2], "and books-all")
local hiddenCount = 0
for _, source in ipairs(RP.Sources()) do if source.key:sub(1, 6) == "books-" then hiddenCount = hiddenCount + 1 end end
eq(hiddenCount, 0, "books sources stay out of the source list")
local function Stop(quest, x)
    return { kind = "stop", name = "Book " .. quest, zone = "Westfall", mapID = 10, x = x, y = x, quests = { "Book " .. quest }, questIds = { quest } }
end
states = { [1] = "inBags", [4] = "missing" }
charStore.turnInRoute = { route = {
    start = { kind = "start", name = "Start" }, keys = { "books-all" },
    legs = { { number = 1, stop = Stop(1, 0.1), steps = {} }, { number = 2, stop = Stop(4, 0.4), steps = {} } },
} }
RP.Restore()
eq(RP.Active(), true, "a saved books route restores")
eq(titles[#titles], "Book Route", "and keeps its title")
eq(table.concat(ns.RouteState.Meta().keys, ","), "books-all")
local legs = ns.RouteState.legs
eq(#legs, 1, "a found book's stop is dropped"); eq(legs[1].stop.questIds[1], 4)
RP.Abort()
states, continent = { [1] = "inBags", [2] = "missing" }, 1415
local refreshed
RP.PlanSources({ "books-here" }, {}, function(message) refreshed = message end)
eq(refreshed, "No books left to find on this continent. Route all continents for the rest.", "a finished here route points to all continents")
continent = nil
RP.PlanSources({ "books-here" }, {}, function(message) refreshed = message end)
eq(refreshed, "No books left to find on this continent. Route all continents for the rest.", "and so does one inside an instance")
states = { [1] = "inBags", [2] = "inLog", [3] = "done", [4] = "inBags" }
RP.PlanSources({ "books-all" }, {}, function(message) refreshed = message end)
eq(refreshed, "Every book is found.")
RP.Abort()
for k, v in pairs(saved) do _G[k] = v end
