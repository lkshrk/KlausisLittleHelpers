local charStore = {}
addon("Core/Core.lua"); addon("Core/Options.lua")
ns.IS_FOREVER = true
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
ns.UI = { Defer = function(_, fn) fn() end }
local errors = 0
_G.geterrorhandler = function() return function() errors = errors + 1 end end
_G.C_Timer = { After = function() end }
_G.C_QuestLog = { IsQuestFlaggedCompleted = function() return false end, GetLogIndexForQuestID = function() end }
local bags, banked = {}, {}
_G.C_Item = { GetItemCount = function(item, bank) return (bags[item] or 0) + (bank and banked[item] or 0) end }
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
addon("Core/Plain.lua"); addon("Core/Reputation.lua")
addon("Features/RepTracker/RepTrackerTurnIns.lua")

local RP, Mix, Src = ns.RoutePlanner, ns.RouteMix, ns.RouteSources
local standing, observed = 3000, {}
local built, hasIndex = false, false
local turnIns = {}
local calls = { ensure = 0, index = 0, build = 0, handIn = 0, builtNow = 0 }
local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function RunTimers() local list = timers; timers = {}; for _, fn in ipairs(list) do fn() end end
local refreshes = 0
ns.Hub = { Refresh = function() refreshes = refreshes + 1 end }
ns.RepTrackerEvents = {
    FactionData = function(id) if id == 576 then return { currentStanding = standing } end end,
    Store = function() return { observed = observed } end,
}
ns.RepTrackerItems = {
    Built = function() return built end, Failed = function() return false end, TurnIns = function(id) return built and turnIns[id] or nil end,
    BuildNow = function() calls.builtNow = calls.builtNow + 1; if hasIndex then built = true end; return built end,
}
ns.Data.RepFactions = { { id = 576, name = "Timbermaw Hold" } }
local handIns = { [7001] = { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5 } }
ns.RepQuests = {
    HandIn = function(id) calls.handIn = calls.handIn + 1; return handIns[id] end,
    HasIndex = function() return hasIndex end,
    Ensure = function() calls.ensure = calls.ensure + 1 end,
}
local R = { StartIndex = function() calls.index = calls.index + 1 end, BuildModel = function() calls.build = calls.build + 1 end,
    MapPoint = function(npc) return npc, npc.name end, HintFor = function(npc) return npc.hint and { text = npc.hint } end,
    QuestName = function(id) return "Quest " .. id end }
ns.RepFinder = R
ns.Waypoints = ns.Waypoints or {}
addon("Features/RepTracker/RepTrackerRoute.lua")
local RT = ns.RepTrackerRoute

RT.Register()
local source = Src.Get("repitems")
ok(source, "the source is registered")
eq(source.title, "Rep hand-ins"); eq(source.verb, "Hand in"); eq(source.refresh, true); eq(source.questLog, false)

local store = ns.CharData("repTracker")
local function Option(quest, items, extra)
    local t = { quests = { quest }, items = items, rep = 10 }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
end

local stops, reason, kept = source.collect()
eq(stops, nil, "no index: collect cannot read")
ok(type(reason) == "string" and reason:find("not loaded yet"), "and says so")
eq(kept, "Rep hand-ins are not loaded yet; their stops stay.", "a refresh reads the stay reason")
eq(source.count(), nil, "no index: count is nil"); RunTimers()
eq(calls.builtNow, 1, "collect tried a build once; count scheduled none")
eq(calls.handIn, 0)

hasIndex = true
turnIns[576] = { Option(7001, { { 100, 10 } }) }
bags[100] = 25
eq(source.count(), nil, "with an index but nothing built, count is nil the first time")
eq(#timers, 1, "and schedules one deferred build"); source.count(); eq(#timers, 1, "only one")
RunTimers()
eq(source.count(), 1, "then counts"); ok(refreshes >= 1, "and the hub refreshes")
ns.RouteState.legs[1] = { stop = { questIds = { 7001 }, sourceKeys = { "repitems" } } }
eq(source.count(), 0, "a hand-in already on the route no longer counts")
ns.RouteState.legs[1] = nil

built, calls.builtNow = false, 0
RT.Reset()
stops = source.collect()
eq(#stops, 1, "no session, index present: collect builds the turn-ins and finds a stop")
eq(stops[1].questIds[1], 7001); eq(stops[1].quests[1], "Quest 7001"); eq(stops[1].mapID, 1)
eq(store.routed[7001].items[1][1], 100, "the needs are stored"); eq(store.routed[7001].items[1][2], 10)

bags[100] = 9
eq(source.count(), 0, "9 held covers nothing"); eq(#source.collect(), 0, "no stop with 9 held")
bags[100] = 25

turnIns[576] = { Option(7001, { { 100, 10 } }, { maxRep = 3000 }) }
eq(#source.collect(), 0, "a hand-in not allowed at this standing gives no stop")
turnIns[576] = { Option(7001, { { 100, 10 }, { 101, 2 } }) }
eq(#source.collect(), 0, "every item must be covered")
bags[101] = 2
eq(#source.collect(), 1, "all items covered")

bags[100], bags[101] = 0, 0
banked[100], banked[101] = 25, 2
eq(#source.collect(), 0, "items only in the bank give no stop")
banked[100], banked[101] = nil, nil
bags[100], bags[101] = 25, 2

handIns[7001] = { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5, hint = "Use the tunnel." }
RT.Reset()
stops = source.collect()
eq(stops[1].hint, "Use the tunnel.", "the entrance hint travels with the stop")

handIns[7001] = nil
RT.Reset()
local lost, unknown = source.collect()
eq(#lost, 0); eq(unknown, 1, "an unlocated hand-in is counted, not dropped")
handIns[7001] = { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5 }
lost, unknown = source.collect()
eq(#lost, 1, "and is looked up again on the next click"); eq(unknown, 0)

turnIns[576] = { Option(7001, { { 100, 10 } }), Option(7002, { { 100, 10 } }) }
handIns[7002] = { name = "Other", mapID = 1, x = 0.6, y = 0.6 }
bags[100] = 10
RT.Reset()
stops = source.collect()
eq(#stops, 1, "two quests sharing an item and one set held: one stop"); eq(stops[1].questIds[1], 7001)
eq(source.count(), 1, "count equals what collect adds")
bags[100] = 20
stops = source.collect()
eq(#stops, 2, "two sets held: two stops")
handIns[7002] = { name = "Grumnus", mapID = 1, x = 0.4, y = 0.5 }
RT.Reset()
stops = source.collect()
eq(#stops, 1, "two quests at one NPC make one stop"); eq(#stops[1].questIds, 2)
store.routed[7099] = { items = { { 100, 1 } } }
source.collect()
eq(store.routed[7099], nil, "an entry whose quest is not in the route and not offered is pruned")

turnIns[576] = { Option(7001, { { 100, 10 } }) }
RT.Reset(); source.collect()
bags[100] = 10
eq(source.done(7001), false, "done at login: still covered")
bags[100] = 9
eq(source.done(7001), true, "a need no longer covered is done")
eq(source.done(7001), true, "and asking again says the same")
bags[100] = 0
banked[100] = 10
eq(source.done(7001), true, "items moved to the bank: done")
banked[100] = nil
bags[100] = 25
standing = 3000
turnIns[576] = { Option(7001, { { 100, 10 } }, { maxRep = 3000 }) }
eq(source.done(7001), true, "capped by standing: done")
turnIns[576] = { Option(7001, { { 100, 10 } }) }
eq(source.done(7001), false, "allowed again")
built = false
turnIns[576] = { Option(7001, { { 100, 10 } }, { maxRep = 3000 }) }
eq(source.done(7001), false, "not built: judged by items only")
eq(source.done(9999), false, "no entry: not done")

local function Total() return calls.ensure + calls.index + calls.build end
R.BuildModel(); eq(Total(), 1, "the spy sees a build"); calls.build = 0
RT.Reset(); local seeded = calls.handIn; source.collect()
ok(calls.handIn > seeded, "the spy sees a lookup made by collect")
hasIndex, built = false, false
RT.Reset()
local handBefore = calls.handIn
source.count(); Mix.Count("repitems"); source.done(7001); source.collect()
RP.Restore(); RP.SweepDone(); RunTimers()
eq(Total(), 0, "no index work at login")
eq(calls.handIn, handBefore, "and no hand-in lookups")

hasIndex, built = true, false
RT.Reset()
local before = calls.handIn
source.done(7001); RP.Restore(); RP.SweepDone()
eq(calls.handIn, before, "done, restore and sweep never look up hand-ins")
eq(errors, 0)

do
    RT.Reset(); built, hasIndex = true, true
    turnIns[576] = { Option(7001, { { 100, 10 } }), Option(7002, { { 100, 1 } }), Option(7003, { { 100, 1 } }), Option(7004, { { 100, 1 } }) }
    local clock, savedClock, every = 0, _G.debugprofilestop, ns.Async.CHECK_EVERY
    _G.debugprofilestop = function() return clock end
    ns.Async.CHECK_EVERY = 1
    local handIn = ns.RepQuests.HandIn
    ns.RepQuests.HandIn = function(id) clock = clock + 3; return handIn(id) end
    local first = calls.handIn
    local got, why = source.collect()
    eq(got, nil, "hand-in places that do not fit one frame are looked up over later frames"); ok(why ~= nil)
    ok(calls.handIn - first < 4, "the first frame stops at its budget")
    while timers[1] do RunTimers() end
    eq(calls.handIn - first, 4, "every hand-in is placed")
    ok(source.collect() ~= nil, "then collect reads them")
    _G.debugprofilestop, ns.Async.CHECK_EVERY, ns.RepQuests.HandIn = savedClock, every, handIn
end

do
    RT.Reset(); built, hasIndex = true, true
    turnIns[576] = { Option(7001, { { 100, 10 } }), Option(7002, { { 100, 1 } }) }
    local clock, savedClock, every = 0, _G.debugprofilestop, ns.Async.CHECK_EVERY
    _G.debugprofilestop = function() return clock end
    ns.Async.CHECK_EVERY = 1
    local handIn = ns.RepQuests.HandIn
    ns.RepQuests.HandIn = function(id) clock = clock + 5; return handIn(id) end
    refreshes = 0
    eq(source.count(), nil, "count before the places are known"); RunTimers()
    ok(ns.Async.Running("KLH_RepHandInPlaces"), "the places job runs over frames")
    eq(source.count(), nil); eq(#timers, 1, "a count while the job runs schedules no second prepare")
    while timers[1] do RunTimers() end
    eq(refreshes, 1, "the hub is refreshed once, when the places are known")
    ok(source.count() ~= nil, "then count reads them")

    RT.Reset()
    errors, refreshes = 0, 0
    ns.RepQuests.HandIn = function() error("broken giver") end
    source.count(); RunTimers()
    while timers[1] do RunTimers() end
    eq(errors, 1, "a failing places job is reported once")
    for _ = 1, 3 do source.count(); RunTimers() end
    eq(errors, 1, "and not retried on later counts")
    eq(#timers, 0, "nothing is scheduled after the failure")
    eq(refreshes, 0, "and the hub is not redrawn over and over")
    _G.debugprofilestop, ns.Async.CHECK_EVERY, ns.RepQuests.HandIn = savedClock, every, handIn
    RT.Reset()
end
