addon("Core/Waypoints.lua")
addon("Core/Guidance/TomTom.lua")
local Wp = ns.Waypoints

local saved = {}
for _, k in ipairs({ "TomTom", "C_AddOns", "geterrorhandler" }) do saved[k] = { rawget(_G, k) } end

local version = "v4.5.0-release"
_G.C_AddOns = {
    IsAddOnLoaded = function() return true end,
    GetAddOnMetadata = function() return version end,
}

local FROM = "KlausisLittleHelpers"
local added, removed, arrowSet, valid = {}, {}, {}, {}
local nextUid = 0
local tomtom = { callbacks = {}, waypoints = {} }
local function Fn() end
tomtom.AddWaypoint = function(_, m, x, y, o)
    local old = tomtom.waypoints[m] and tomtom.waypoints[m][tomtom:GetKeyArgs(m, x, y, o.title)]
    if old then return old end
    nextUid = nextUid + 1
    local uid = { id = nextUid, from = o.from, title = o.title, arrivaldistance = 15 }
    added[#added + 1] = { m = m, x = x, y = y, opts = o, uid = uid }
    valid[uid] = true
    tomtom.waypoints[m] = tomtom.waypoints[m] or {}
    tomtom.waypoints[m][tomtom:GetKeyArgs(m, x, y, o.title)] = uid
    uid.m, uid.x, uid.y = m, x, y
    return uid
end
tomtom.GetKeyArgs = function(_, m, x, y, t) return m .. ":" .. x .. ":" .. y .. ":" .. tostring(t) end
local function Drop(uid)
    valid[uid] = nil
    tomtom.waypoints[uid.m][tomtom:GetKeyArgs(uid.m, uid.x, uid.y, uid.title)] = nil
    if tomtom.callbacks.WaypointRemoved then tomtom.callbacks.WaypointRemoved("WaypointRemoved", uid) end
end
tomtom.RemoveWaypoint = function(_, uid) removed[#removed + 1] = uid; Drop(uid) end
tomtom.IsValidWaypoint = function(_, uid) return valid[uid] == true end
tomtom.WaypointExists = function(_, m, x, y, t)
    return tomtom.waypoints[m] ~= nil and tomtom.waypoints[m][tomtom:GetKeyArgs(m, x, y, t)] ~= nil
end
tomtom.SetCrazyArrow = function(_, uid) arrowSet[#arrowSet + 1] = uid end
tomtom.ClearCrazyArrowPoint = Fn
tomtom.IsCrazyArrowEmpty = function() return true end
tomtom.DefaultCallbacks = function(_, opts)
    return { distance = { [15] = function(_, uid) Drop(uid) end } }
end
tomtom.RegisterCallback = function(owner, event, fn) tomtom.callbacks[event] = fn end
local DOCUMENTED = { AddWaypoint = true, RemoveWaypoint = true, IsValidWaypoint = true, WaypointExists = true,
    DefaultCallbacks = true, SetCrazyArrow = true, ClearCrazyArrowPoint = true, IsCrazyArrowEmpty = true,
    RegisterCallback = true, SuppressFeature = true, ReleaseFeature = true }
local reads = {}
local proxy = setmetatable({}, { __index = function(_, k) reads[k] = true; return tomtom[k] end })
_G.TomTom = proxy

local tt = Wp.Provider()
eq(tt and tt.key, "tomtom", "the TomTom provider registers and resolves")
eq(tt.label, "TomTom"); eq(tt.caps.marks, true); eq(tt.caps.arrow, true); eq(tt.caps.arrival, true)
eq(tt.available(), true, "4.5.0-release is supported")

version = "v4.3.12"
local okOld, reason = tt.available()
eq(okOld, false, "4.3.12 is too old")
eq(reason, "Update TomTom to 4.4.0 or newer.")
eq(Wp.Reason("tomtom"), "Update TomTom to 4.4.0 or newer.", "the facade exposes the reason")
version = "v4.5.0-release"
eq(Wp.Reason("tomtom"), nil, "no reason while available")
_G.TomTom = nil
eq(Wp.Reason("tomtom"), "Install TomTom.")
local okNone, reasonNone = tt.available()
eq(okNone, false); eq(reasonNone, "Install TomTom.", "missing TomTom")
_G.TomTom = proxy

local events = { arrived = {}, removed = {}, added = {} }
local sink = {
    arrived = function(h) events.arrived[#events.arrived + 1] = h end,
    removed = function(h) events.removed[#events.removed + 1] = h end,
    added = function(h) events.added[#events.added + 1] = h end,
    arrow = Fn, reloaded = Fn,
}
tt.watch(sink)
local regs = 0
for _ in pairs(tomtom.callbacks) do regs = regs + 1 end
eq(regs, 4, "four callbacks")
local before = tomtom.callbacks
tt.watch(sink)
eq(tomtom.callbacks, before, "watch registers once per TomTom table")

local p = { mapID = 1, x = 0.1, y = 0.2 }
local uid = tt.mark(p, "A", {})
eq(added[1].opts.from, FROM); eq(added[1].opts.persistent, false); eq(added[1].opts.crazy, false)
eq(added[1].opts.title, "A"); eq(uid, added[1].uid, "mark returns the uid")
eq(added[1].opts.cleardistance, nil, "no clear distance by default")

local keep = tt.mark(p, "K", { keepOnArrival = true })
eq(added[2].opts.cleardistance, 0, "keepOnArrival sets cleardistance 0")
added[2].opts.callbacks.distance[15]("distance", keep)
eq(#events.arrived, 1, "the wrapped distance callback fires arrived once")
eq(events.arrived[1], keep)
eq(#events.removed, 1, "removed reaches the sink once when TomTom clears it")
eq(events.removed[1], keep)

events.removed = {}
tomtom.callbacks.WaypointRemoved("WaypointRemoved", uid)
eq(events.removed[1], uid, "WaypointRemoved fires sink.removed")
eq(#events.removed, 1)
uid = tt.mark(p, "A", {})
local n = #added
local shown = tt.show(p, "A", {})
eq(#added, n, "show on an existing point adds nothing")
eq(arrowSet[#arrowSet], uid, "and moves the arrow to the existing uid")
eq(shown, uid)
eq(tt.exists(p, "A"), true)

local fresh = tt.show({ mapID = 2, x = 0.5, y = 0.5 }, "B", {})
eq(#added, n + 1, "a new point is added")
eq(added[#added].opts.crazy, true, "and takes the arrow")
eq(fresh, added[#added].uid)
tt.show({ mapID = 4, x = 0.5, y = 0.5 }, "C", { arrow = false })
eq(added[#added].opts.crazy, false, "arrow = false leaves the arrow alone")

local foreign = tomtom.AddWaypoint(tomtom, 3, 0.1, 0.1, { title = "other", from = "Other" })
local n2 = #added
local onForeign = tt.show({ mapID = 3, x = 0.1, y = 0.1 }, "other", {})
eq(onForeign, foreign, "show on a foreign point reuses its uid")
eq(arrowSet[#arrowSet], foreign, "and moves the arrow to it")
eq(#added, n2, "without adding a waypoint")
removed = {}
tt.remove(foreign)
eq(#removed, 0, "remove never removes a foreign waypoint")
eq(valid[foreign], true)
tt.clearAll()
for _, r in ipairs(removed) do eq(r.from, FROM, "clearAll removes only KLH waypoints") end
ok(#removed >= 2, "clearAll removed the KLH waypoints")
eq(valid[foreign], true, "a foreign waypoint stays")

eq(tt.arrowName, "TomTom", "the arrow is named TomTom")
tt.clearArrow(); tt.arrowEmpty(); tt.valid(fresh)
for k in pairs(reads) do ok(DOCUMENTED[k], "only documented TomTom API is read: " .. tostring(k)) end
ok(not reads.waypoints and not reads.GetKeyArgs, "no internal table or key helper is read")

eq(tt.available(), true)
version = "4.4.0-beta"
eq(tt.available(), true, "4.4.0-beta, the first callback version, is supported")
for _, bad in ipairs({ "4.4.0-alpha", "4.4.0-bogus", "4.4.0-beta-garbage", "4.4.0bad" }) do
    version = bad
    eq(tt.available(), false, "unsupported version " .. bad)
end
version = nil
eq(tt.available(), false, "a loaded TomTom with no version is unsupported")
eq(Wp.Reason("tomtom"), "Update TomTom to 4.4.0 or newer.")
version = "v4.4.1-release"
local removeMethod = tomtom.RemoveWaypoint
tomtom.RemoveWaypoint = nil
eq(tt.available(), false, "a missing required method disables TomTom")
tomtom.RemoveWaypoint = removeMethod
local addons = _G.C_AddOns
_G.C_AddOns = nil
eq(tt.available(), false, "no addon API disables TomTom")
_G.C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return nil end }
eq(tt.available(), false, "a TomTom table without the TomTom addon loaded is not TomTom")
_G.C_AddOns = addons
eq(tt.available(), true)

local heard, reported = {}, {}
local savedHandler = _G.geterrorhandler
_G.geterrorhandler = function() return function(err) reported[#reported + 1] = err end end
Wp.Listen("first", { added = function() error("listener broke") end })
Wp.Listen("second", { added = function(h) heard[#heard + 1] = h end })
tomtom.callbacks.WaypointAdded("WaypointAdded", "x")
eq(heard[1], "x", "a throwing listener does not stop the next one")
eq(#reported, 1, "its error goes to the error handler")
ok(tostring(reported[1]):find("listener broke", 1, true))
Wp.Listen("first", {})
_G.geterrorhandler = savedHandler

for k, v in pairs(saved) do _G[k] = v[1] end
