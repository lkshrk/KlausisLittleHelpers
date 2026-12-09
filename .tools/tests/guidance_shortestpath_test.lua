local queued = {}
local combat = false
ns.UI = { Defer = function(key, fn) if combat then queued[key] = fn else fn() end end }
local function Flush() combat = false; local q = queued; queued = {}; for _, fn in pairs(q) do fn() end end
ns.IS_FOREVER = true
addon("Core/Waypoints.lua")
addon("Core/Guidance/ShortestPath.lua")
local Wp = ns.Waypoints
local P = ns.ShortestPathProvider

local saved = { ShortestPathForever = { rawget(_G, "ShortestPathForever") }, GetTime = { rawget(_G, "GetTime") } }

local OWNER = "KlausisLittleHelpers"
local clock = 0
_G.GetTime = function() clock = clock + 1; return clock end
local stop, stopReason = nil, "none"
local ended = { nil }
local navs, cancels, subs, observers = {}, 0, {}, {}
local refuse = false
local api = {
    version = 2,
    Navigate = function(owner, map, x, y, title, kind)
        if refuse then return false end
        navs[#navs + 1] = { owner = owner, map = map, x = x, y = y, title = title, kind = kind }
        stop, stopReason, ended[1] = 1, nil, nil
        return true
    end,
    Cancel = function(owner)
        if owner ~= OWNER or not stop then return false end
        cancels = cancels + 1
        stop, stopReason, ended[1] = nil, "none", "cancelled"
        return true
    end,
    CurrentStop = function(owner)
        if owner ~= OWNER then return nil, "none" end
        return stop, stopReason
    end,
    Ended = function() return ended[1], ended[2] end,
    Subscribe = function(fn)
        subs[#subs + 1] = fn
        return function() for i, f in ipairs(subs) do if f == fn then table.remove(subs, i) return end end end
    end,
    ObserveStops = function(owner, fn)
        observers[#observers + 1] = fn
        return function() end
    end,
}
local function Notify() for _, fn in ipairs({ unpack(subs) }) do fn() end end

_G.InCombatLockdown = function() return combat end

_G.ShortestPathForever = nil
eq(Wp.Providers()[1].key, "shortestpath", "the provider registers")
eq(P.available(), false, "unavailable without the addon")
ok(Wp.Reason("shortestpath"):find("Install"), "reason asks to install")
_G.ShortestPathForever = { API = { version = 1 } }
ok(Wp.Reason("shortestpath"):find("Update"), "an old version asks to update")
_G.ShortestPathForever = { API = { version = 2, Navigate = api.Navigate } }
ok(Wp.Reason("shortestpath"):find("Update"), "a missing function asks to update")
ns.IS_FOREVER = false
_G.ShortestPathForever = { API = api }
eq(P.available(), false, "unavailable on retail")
ns.IS_FOREVER = true
eq(P.available(), true, "available on Forever with the full API")
eq(P.key, "shortestpath"); eq(P.label, "Shortest Path"); eq(P.order, 2); eq(P.arrowName, "Shortest Path")
eq(P.caps.marks, false); eq(P.caps.arrow, true); eq(P.caps.arrival, true)

local ev = { removed = {}, arrived = {}, arrow = 0 }
local sink = {
    removed = function(h) ev.removed[#ev.removed + 1] = h end,
    arrived = function(h) ev.arrived[#ev.arrived + 1] = h end,
    arrow = function() ev.arrow = ev.arrow + 1 end,
    added = function() end, reloaded = function() end,
}
P.watch(sink); P.watch(sink)
eq(#observers, 1, "stops are observed once"); eq(#subs, 1, "changes are subscribed once")
eq(P.arrowEmpty(), true, "no journey: the arrow is empty")

combat = true
local h = P.show({ mapID = 1, x = 0.25, y = 0.5 }, "A", {})
local h3 = P.show({ mapID = 2, x = 0.3, y = 0.4 }, "B", {})
ok(h and h3, "a handle comes back at once in combat")
eq(#ev.removed, 1, "the second show releases the first"); eq(ev.removed[1], h)
eq(P.arrowEmpty(), false, "a pending handle is a live journey")
eq(#navs, 0, "Navigate waits for the end of combat")
Flush()
eq(#navs, 1, "Navigate runs once"); eq(navs[1].owner, OWNER); eq(navs[1].map, 2)
eq(navs[1].x, 0.3); eq(navs[1].y, 0.4); eq(navs[1].title, "B")
eq(P.valid(h3), true, "the last handle is valid once the journey is current")
eq(P.valid(h), false, "an older handle is not")
eq(P.arrowEmpty(), false)

observers[1]("settled", 1, {}, {})
eq(#ev.arrived, 0, "only arrived counts")
ev.removed = {}
observers[1]("arrived", 1, {}, {})
eq(#ev.arrived, 1, "arrival fires once"); eq(ev.arrived[1], h3)
observers[1]("arrived", 1, {}, {})
eq(#ev.arrived, 1, "and not again")
eq(#ev.removed, 1, "the arrived handle is released")

stop, stopReason, ended[1] = 1, nil, nil
h3 = P.show({ mapID = 2, x = 0.3, y = 0.4 }, "B", {})
Flush()
ev.removed = {}
stop, stopReason, ended[1] = nil, "none", "replaced"
Notify()
eq(#ev.removed, 1, "a replaced journey removes the handle"); eq(ev.removed[1], h3)
Notify()
eq(#ev.removed, 1, "only once")
eq(P.valid(h3), false, "a released handle is never valid again")
cancels = 0
P.remove(h3); P.clearArrow(h3)
eq(cancels, 0, "remove and clearArrow on a released handle do nothing")

P.show({ mapID = 3, x = 0.1, y = 0.1 }, "C", {})
Flush()
ev.removed = {}
ended[1] = "cancelled"; stop, stopReason = nil, "none"
Notify()
eq(#ev.removed, 1, "a cancelled journey removes the handle")

local h5 = P.show({ mapID = 3, x = 0.1, y = 0.1 }, "C", {})
Flush()
ev.removed = {}
P.remove(h5)
eq(cancels, 1, "remove cancels our journey"); eq(#ev.removed, 1, "and reports removed once")
Notify()
eq(#ev.removed, 1, "the later change adds nothing")

refuse = true
ev.removed = {}
local h6 = P.show({ mapID = 4, x = 0.2, y = 0.2 }, "D", {})
Flush()
eq(#ev.removed, 1, "a refused Navigate reports removed"); eq(ev.removed[1], h6)
eq(P.valid(h6), false)
eq(h6.refused, true, "the refused handle says so")
refuse = false
local accepted = P.show({ mapID = 4, x = 0.3, y = 0.3 }, "E", {})
eq(accepted.refused, nil, "an accepted handle is not refused")

local pcallOK = pcall(P.show, { mapID = "x", x = 0.2, y = 0.2 }, "bad", {})
ok(pcallOK, "a bad point does not error")
eq(P.show({ mapID = 1, x = 2, y = 0.2 }, "bad", {}), nil, "an out-of-range point gets no handle")

local h7 = P.show({ mapID = 5, x = 0.5, y = 0.5 }, "E", {})
Flush()
cancels = 0
P.clearArrow(h7)
eq(cancels, 1, "clearArrow cancels our journey")
eq(P.valid(h7), false)

stop, stopReason = nil, "loading"
subs = {}
P.clearArrow()
eq(cancels, 1, "a loading journey is not cancelled yet")
ok(#subs >= 1, "it waits through Subscribe")
stop, stopReason = 1, nil
Notify()
eq(cancels, 2, "it cancels once loaded")
Notify()
eq(cancels, 2, "and the wait is over")

stop, stopReason = nil, "loading"
subs = {}
P.clearArrow()
stop, stopReason = nil, "none"
Notify()
stop, stopReason = 1, nil
Notify()
eq(cancels, 2, "a journey that became foreign is never cancelled")

addon("Core/Guidance/ShortestPath.lua")
P = ns.ShortestPathProvider
stop, stopReason = 1, nil
P.CancelStale()
eq(cancels, 3, "CancelStale cancels an owned journey at login")
stop, stopReason = 1, nil
local h8 = P.show({ mapID = 6, x = 0.5, y = 0.5 }, "F", {})
Flush()
P.CancelStale()
eq(cancels, 3, "CancelStale leaves a journey this session started")

P.watch(sink)
ev.removed, ev.arrived = {}, {}
local ha = P.show({ mapID = 7, x = 0.5, y = 0.5 }, "G", {})
Flush()
ev.removed = {}
observers[#observers]("arrived", 1, {}, {})
eq(#ev.arrived, 1, "arrival is reported once"); eq(ev.arrived[1], ha)
eq(#ev.removed, 1, "and the handle is released, as TomTom does"); eq(ev.removed[1], ha)
eq(P.valid(ha), false, "an arrived handle is not valid")
stop, stopReason, ended[1] = nil, "none", "arrived"
Notify()
eq(#ev.arrived, 1, "the Ended arrived adds no second arrival"); eq(#ev.removed, 1)
eq(P.arrowEmpty(), true, "after arrival the arrow is empty")

ev.removed, ev.arrived = {}, {}
P.show({ mapID = 7, x = 0.6, y = 0.5 }, "H", {})
Flush()
stop, stopReason, ended[1] = nil, "none", "arrived"
Notify()
eq(#ev.arrived, 1, "Ended arrived alone still reports arrival"); eq(#ev.removed, 1)
eq(P.arrowEmpty(), true)

stop, stopReason = nil, "loading"
subs = {}
P.clearArrow()
combat = true
local hc = P.show({ mapID = 8, x = 0.5, y = 0.5 }, "I", {})
Flush()
cancels = 0
stop, stopReason = 1, nil
Notify()
eq(cancels, 0, "a stale loading waiter does not cancel a new journey")
eq(P.valid(hc), true)

local hd = P.show({ mapID = 8, x = 0.7, y = 0.5 }, "J", {})
Flush()
cancels = 0
P.remove(hc); P.clearArrow(hc)
eq(cancels, 0, "a handle that is not current cancels nothing")
eq(P.valid(hd), true)

local before = #observers
local api2 = {}
for k, v in pairs(api) do api2[k] = v end
local undone = 0
api2.Subscribe = function(fn) subs[#subs + 1] = fn; return function() undone = undone + 1 end end
_G.ShortestPathForever = { API = api2 }
P.show({ mapID = 9, x = 0.5, y = 0.5 }, "K", {})
Flush()
eq(#observers, before + 1, "a replaced API is observed once on first use")
P.valid(hd); P.arrowEmpty()
eq(#observers, before + 1, "and not again")
_G.ShortestPathForever = { API = api }
P.available()
eq(undone, 1, "the old subscription is dropped when the API changes")
_G.ShortestPathForever = { API = api }

_G.ShortestPathForever = { API = api }
P.watch(sink)
combat = false
local hx = P.show({ mapID = 10, x = 0.5, y = 0.5 }, "L", {})
Flush()
local nextH, emptyInside
local oldRemoved = sink.removed
sink.removed = function(x)
    oldRemoved(x)
    if x == hx then
        emptyInside = P.arrowEmpty()
        nextH = P.show({ mapID = 10, x = 0.9, y = 0.5 }, "M", {})
    end
end
local navCount = #navs
cancels = 0
observers[#observers]("arrived", 1, {}, {})
eq(emptyInside, true, "the arrow is empty inside the arrival callbacks")
eq(#navs, navCount + 1, "the next point is sent from inside the callback")
ended[1] = "arrived"; ended[2] = 1
Notify()
eq(cancels, 0, "the old journey's end does not cancel the new one")
eq(P.valid(nextH), true, "and the new handle stays valid")
sink.removed = oldRemoved

local flaky = 0
local api3 = {}
for k, v in pairs(api) do api3[k] = v end
api3.Subscribe = function(fn)
    flaky = flaky + 1
    if flaky == 1 then error("not ready") end
    return api.Subscribe(fn)
end
_G.ShortestPathForever = { API = api3 }
local obsBefore = #observers
P.available()
local subBefore = #subs
P.available()
eq(#subs, subBefore + 1, "a failed attach is retried on the next probe")
ok(#observers >= obsBefore + 1, "and observed")
_G.ShortestPathForever = { API = api }

_G.ShortestPathForever = setmetatable({}, { __index = function() error("boom") end })
ok(pcall(function() P.available(); P.valid(h8); P.arrowEmpty(); P.clearArrow(); P.CancelStale(); P.show({ mapID = 1, x = 0.5, y = 0.5 }, "Z", {}) end),
    "a root whose index errors never errors into the caller")

_G.ShortestPathForever = { API = setmetatable({}, { __index = function() error("boom") end }) }
local safe = pcall(function() P.available(); P.valid(h8); P.arrowEmpty(); P.clearArrow() end)
ok(safe, "a hostile API never errors into the caller")

for k, v in pairs(saved) do _G[k] = v[1] end
