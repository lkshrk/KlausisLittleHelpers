ns.UI = { Defer = function(_, fn) fn() end }
addon("Core/Waypoints.lua")
addon("Core/Guidance/Game.lua")
addon("Core/Guidance/EllesmereUI.lua")
local Wp = ns.Waypoints

local saved = {}
for _, k in ipairs({ "C_Map", "C_SuperTrack", "UiMapPoint", "CreateFrame", "C_AddOns" }) do saved[k] = { rawget(_G, k) } end

local user = nil
_G.C_Map = {
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(p) user = p end,
    GetUserWaypoint = function() return user end,
    HasUserWaypoint = function() return user ~= nil end,
    ClearUserWaypoint = function() user = nil end,
}
_G.UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end, IsSuperTrackingUserWaypoint = function() return true end }
_G.CreateFrame = function()
    local f = { events = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(name, fn) self[name] = fn end
    return f
end

local loaded = false
_G.C_AddOns = { IsAddOnLoaded = function(name) return loaded and name == "EllesmereUIQoL" end }

local rows = {}
for _, r in ipairs(Wp.Providers()) do rows[r.key] = r end
ok(rows.ellesmereui, "the provider is registered")
eq(rows.ellesmereui.label, "EllesmereUI arrow")
eq(rows.ellesmereui.available, false, "unavailable while the folder is not loaded")
eq(rows.ellesmereui.reason, "Install EllesmereUI (QoL) and turn on its Waypoint Arrow.")
eq(Wp.Reason("ellesmereui"), "Install EllesmereUI (QoL) and turn on its Waypoint Arrow.")
eq(Wp.Provider().key, "game", "the game provider still resolves without it")

loaded = true
eq(Wp.Reason("ellesmereui"), nil, "no reason once the folder is loaded")
eq(Wp.Provider().key, "ellesmereui", "auto prefers it over the game provider")
ns.GetSettings = function() return { provider = "ellesmereui" } end
local spec = Wp.Provider()
eq(spec.arrowName, "EllesmereUI", "the arrow is named EllesmereUI")
eq(spec.key, "ellesmereui", "it can be chosen")
eq(spec.caps.marks, false); eq(spec.caps.arrow, true); eq(spec.caps.arrival, true)
eq(spec.arrowEmpty(), true, "the arrow is empty with no user waypoint")

local h = spec.show({ mapID = 1, x = 0.25, y = 0.5 }, "A", {})
eq(h and h.mapID, 1)
eq(user and user.uiMapID, 1, "show sets the user waypoint")
eq(user.position.x, 0.25)
eq(spec.arrowEmpty(), false, "the arrow is busy with a user waypoint")
eq(spec.valid(h), true)
spec.clearArrow(h)
eq(user, nil, "clearArrow clears our waypoint")

ns.GetSettings = function() return { provider = "game" } end
local game = Wp.Provider()
ns.GetSettings = function() return { provider = "auto" } end

local events = { removed = {}, arrived = {}, arrow = 0 }
local sink = {
    removed = function(x) events.removed[#events.removed + 1] = x end,
    arrived = function(x) events.arrived[#events.arrived + 1] = x end,
    arrow = function() events.arrow = events.arrow + 1 end,
    added = function() end, reloaded = function() end,
}
local frames = 0
local baseCreate = _G.CreateFrame
local frame
_G.CreateFrame = function() frames = frames + 1; frame = baseCreate(); return frame end
spec.watch(sink); game.watch(sink)
eq(frames, 1, "both providers share one frame")

local a = spec.show({ mapID = 1, x = 0.3, y = 0.3 }, "A", {})
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
frame:OnEvent("NAVIGATION_DESTINATION_REACHED", true)
eq(#events.arrived, 1, "arrived once through the shared sink"); eq(events.arrived[1], a)

local b = spec.show({ mapID = 1, x = 0.3, y = 0.3 }, "A", {})
eq(#events.removed, 1, "the old handle is removed once"); eq(events.removed[1], a)
spec.remove(a)
ok(user, "removing the stale handle keeps the new waypoint")
eq(spec.valid(b), true); eq(spec.valid(a), false)
eq(#events.removed, 1, "no second removed")
spec.remove(b)
frame:OnEvent("USER_WAYPOINT_UPDATED")
eq(#events.removed, 2, "removal through the spec is reported once"); eq(events.removed[2], b)

loaded = false
eq(Wp.Provider().key, "game", "with the QoL folder absent auto resolves to game")
loaded = true
_G.C_Map = {}
local okAvail, reason = spec.available()
eq(okAvail, false, "the folder alone is not enough")
eq(reason, "The game waypoint is not available on this client.", "the game reason is passed on")

local text = assert(io.open("Core/Guidance/EllesmereUI.lua", "r")):read("*a")
local code = text:gsub('"[^"\n]*"', '""')
ok(not code:find("EllesmereUI", 1, true), "no identifier mentions EllesmereUI outside strings")
ok(not code:find("EUI", 1, true), "no EUI identifier")

for k, v in pairs(saved) do _G[k] = v[1] end
