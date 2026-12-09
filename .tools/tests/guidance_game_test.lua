ns.UI = { Defer = function(_, fn) fn() end }
addon("Core/Waypoints.lua")
addon("Core/Guidance/Game.lua")
local Wp = ns.Waypoints

local saved = {}
for _, k in ipairs({ "C_Map", "C_SuperTrack", "UiMapPoint", "CreateFrame", "issecretvalue", "C_Timer" }) do saved[k] = { rawget(_G, k) } end

local user, sets, clears, tracked, canSet = nil, 0, 0, 0, true
_G.C_Map = {
    CanSetUserWaypointOnMap = function(m) return canSet and m ~= 999 end,
    SetUserWaypoint = function(p) user = p; sets = sets + 1 end,
    GetUserWaypoint = function() return user end,
    HasUserWaypoint = function() return user ~= nil end,
    ClearUserWaypoint = function() user = nil; clears = clears + 1 end,
}
_G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
local superOn = true
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) if on then tracked = tracked + 1 end end,
    IsSuperTrackingUserWaypoint = function() return superOn end }

local frame
_G.CreateFrame = function()
    frame = { events = {} }
    function frame:RegisterEvent(e) self.events[e] = true end
    function frame:SetScript(name, fn) self[name] = fn end
    return frame
end

local game = Wp.Provider()
eq(game and game.key, "game", "the game provider resolves with no other provider")
eq(game.label, "Game waypoint")
eq(game.caps.marks, false); eq(game.caps.arrow, false); eq(game.caps.arrival, true)
eq(game.available(), true)

local p = { mapID = 1, x = 0.25, y = 0.5 }
local h = game.show(p, "A", {})
eq(h and h.mapID, 1); eq(h.x, 0.25); eq(h.y, 0.5)
eq(user and user.uiMapID, 1, "the user waypoint is set"); eq(tracked, 1, "and super-tracked")
eq(game.valid(h), true)

local events = { removed = {}, arrived = {}, arrow = 0 }
local sink = {
    removed = function(x) events.removed[#events.removed + 1] = x end,
    arrived = function(x) events.arrived[#events.arrived + 1] = x end,
    arrow = function(x) events.arrow = events.arrow + 1; events.arrowArg = x end,
    added = function() end, reloaded = function() end,
}
game.watch(sink)
ok(frame.events.SUPER_TRACKING_CHANGED, "tracking changes are watched")
ok(frame.events.USER_WAYPOINT_UPDATED and frame.events.NAVIGATION_DESTINATION_REACHED, "both events are watched")
local watched = frame
game.watch(sink)
eq(frame, watched, "watching twice makes one frame")

frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 0, "our own waypoint is no removal")

frame:OnEvent("NAVIGATION_DESTINATION_REACHED", false)
eq(#events.arrived, 0, "a non-waypoint arrival is ignored")
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "a waypoint arrival fires arrived"); eq(events.arrived[1], h)
eq(game.arrowEmpty(), true, "an arrived handle no longer holds the arrow")
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "a second arrival at the same handle is not reported again")

superOn = false
frame:OnEvent("SUPER_TRACKING_CHANGED")
eq(events.arrow, 1, "untracking our waypoint clears the arrow once")
frame:OnEvent("SUPER_TRACKING_CHANGED")
eq(events.arrow, 1, "and not again"); eq(game.valid(h), true, "the handle stays valid")
eq(#events.removed, 0)
superOn = true
events.arrow = 0

local refused = game.show({ mapID = 999, x = 0.5, y = 0.5 }, "X", {})
eq(refused, nil, "a map that refuses a waypoint gets none")
eq(user.uiMapID, 1, "and the user waypoint is untouched")
canSet = false
local before = sets
eq(game.show({ mapID = 2, x = 0.1, y = 0.1 }, "Y", {}), nil)
eq(sets, before, "nothing is set when the map forbids it")
canSet = true

user = _G.UiMapPoint.CreateFromCoordinates(7, 0.9, 0.9)
eq(game.valid(h), false, "a foreign waypoint invalidates the handle")
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 1, "removed fires once"); eq(events.removed[1], h)
eq(events.arrow, 1, "arrow(nil) follows once"); eq(events.arrowArg, nil)
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 1, "and not again")
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "no arrival once the waypoint is not ours")

local h0 = game.show(p, "A", {})
user = _G.UiMapPoint.CreateFromCoordinates(1, 0.251, 0.5)
eq(game.valid(h0), false, "a point 0.001 away is not ours")
clears = 0
game.remove(h0)
eq(clears, 0, "remove leaves a near foreign point alone")
user = nil
clears = 0
game.remove(h); game.clearArrow(h)
eq(clears, 0, "remove and clearArrow leave a foreign waypoint alone")

local h1 = game.show(p, "A", {})
events.removed = {}
local h2 = game.show({ mapID = 3, x = 0.4, y = 0.4 }, "B", {})
eq(#events.removed, 1, "a second show reports the first handle removed"); eq(events.removed[1], h1)
events.removed = {}
game.remove(h2)
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 1, "our own remove reports removed once"); eq(events.removed[1], h2)
eq(clears, 1, "remove clears our own waypoint"); eq(user, nil)
eq(game.valid(h2), false)

local h3 = game.show(p, "A", {})
game.clearArrow(h3)
eq(user, nil, "clearArrow clears our own waypoint")

local timers = {}
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function NextFrame()
    local due = timers
    timers = {}
    for _, fn in ipairs(due) do fn() end
end
local function Reset() events.removed, events.arrived, events.arrow, events.arrowArg = {}, {}, 0, nil end

Reset()
local ha = game.show(p, "A", {})
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
user = nil
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.arrived, 1, "arrival before clearing is reported"); eq(events.arrived[1], ha)
eq(#events.removed, 0, "an empty waypoint waits one frame")
NextFrame()
eq(#events.removed, 1, "then reports removed once"); eq(events.removed[1], ha)
eq(events.arrow, 1, "and clears the arrow once")
frame:OnEvent("USER_WAYPOINT_UPDATED"); NextFrame()
eq(#events.removed, 1, "and not again")

Reset()
local hb = game.show(p, "A", {})
user = nil
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 0, "a clear without a foreign waypoint is not reported in the same frame")
eq(game.valid(hb), true, "the handle stays ours until the frame ends")
frame:OnEvent("USER_WAYPOINT_UPDATED")
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "an arrival after the clear in the same frame is reported"); eq(events.arrived[1], hb)
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "once")
eq(#timers, 1, "one wait per clear")
NextFrame()
eq(#events.removed, 1, "removed follows the arrival once"); eq(events.removed[1], hb)
eq(game.valid(hb), false)
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "no arrival after the release")

Reset()
local hc = game.show(p, "A", {})
user = nil
frame:OnEvent("USER_WAYPOINT_UPDATED")
NextFrame()
eq(#events.arrived, 0, "a plain clear is no arrival")
eq(#events.removed, 1, "but a removal"); eq(events.removed[1], hc); eq(events.arrow, 1)

Reset()
local hd = game.show(p, "A", {})
user = _G.UiMapPoint.CreateFromCoordinates(7, 0.9, 0.9)
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 1, "an external replacement is reported at once"); eq(events.removed[1], hd)
eq(#timers, 0, "without waiting")
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 0, "and the replaced handle never arrives")

Reset()
local he = game.show(p, "A", {})
user = nil
frame:OnEvent("USER_WAYPOINT_UPDATED")
local hf = game.show({ mapID = 3, x = 0.4, y = 0.4 }, "B", {})
eq(#events.removed, 1, "a new show during the wait releases the old handle once"); eq(events.removed[1], he)
NextFrame()
eq(#events.removed, 1, "the wait then reports nothing"); eq(game.valid(hf), true)
clears = 0
game.remove(hf)
eq(clears, 1)
_G.C_Timer = nil

local secret = {}
_G.issecretvalue = function(v) return v == secret end
local h4 = game.show(p, "A", {})
user = secret
local okCall, res = pcall(game.valid, h4)
eq(okCall, true, "a secret waypoint does not error"); eq(res, false, "and is not valid")

_G.C_Map = {}
eq(game.available(), false, "without SetUserWaypoint the provider is unavailable")
eq(type(Wp.Reason("game")), "string", "with a reason")
eq(Wp.Provider(), nil, "and nothing resolves")
_G.C_Map = { SetUserWaypoint = function() end }
_G.UiMapPoint = nil
eq(game.available(), false, "UiMapPoint is required")
_G.UiMapPoint = {}; _G.C_SuperTrack = {}
eq(game.available(), false, "so is super tracking")

for k, v in pairs(saved) do _G[k] = v[1] end
