local _, ns = ...

local Wp = ns.Waypoints
local Plain = ns.Plain
local EPSILON = 0.0001

local sink, frame, current = nil, nil, nil

local function Available()
    local map, track = _G.C_Map, _G.C_SuperTrack
    if type(map) == "table" and type(map.SetUserWaypoint) == "function" and type(_G.UiMapPoint) == "table"
        and type(track) == "table" and type(track.SetSuperTrackedUserWaypoint) == "function" then
        return true
    end
    return false, "The game waypoint is not available on this client."
end

local function UserPoint()
    if type(_G.C_Map) ~= "table" or type(_G.C_Map.GetUserWaypoint) ~= "function" then return nil end
    local point = Plain.Value(_G.C_Map.GetUserWaypoint())
    if type(point) ~= "table" then return nil end
    local position = Plain.Value(point.position)
    if type(position) ~= "table" then return nil end
    local mapID, x, y = Plain.Number(point.uiMapID), Plain.Number(position.x), Plain.Number(position.y)
    if not (mapID and x and y) then return nil end
    return mapID, x, y
end

local function Holds(h)
    local mapID, x, y = UserPoint()
    return mapID == h.mapID and math.abs(x - h.x) < EPSILON and math.abs(y - h.y) < EPSILON
end

local function Valid(h)
    if not h or h.gone then return false end
    return h.clearing or Holds(h)
end

local function Release(h)
    if current == h then current = nil end
    if h.gone then return end
    h.gone = true
    if sink then sink.removed(h) end
end

local function Clear(h)
    if not Valid(h) then return end
    if Holds(h) then _G.C_Map.ClearUserWaypoint() end
    Release(h)
end

local function Gone(h)
    if h.gone or Holds(h) then return end
    Release(h)
    sink.arrow(nil)
end

local function OnEvent(_, event, isWaypoint)
    local h = current
    if not (sink and h) then return end
    if event == "NAVIGATION_DESTINATION_REACHED" then
        if Plain.Flag(isWaypoint) and (Valid(h) or h.clearing) and not h.arrived then
            h.arrived = true
            sink.arrived(h)
        end
    elseif event == "USER_WAYPOINT_UPDATED" then
        if Valid(h) then return end
        local timer = _G.C_Timer
        if UserPoint() or not (timer and timer.After) then return Gone(h) end
        -- An arrival may clear the waypoint before NAVIGATION_DESTINATION_REACHED fires in the same frame.
        h.clearing = true
        timer.After(0, function()
            h.clearing = nil
            Gone(h)
        end)
    elseif event == "SUPER_TRACKING_CHANGED" then
        local track = _G.C_SuperTrack
        local tracking = track and track.IsSuperTrackingUserWaypoint and Plain.Flag(track.IsSuperTrackingUserWaypoint())
        if not tracking and not h.untracked and not h.gone and Holds(h) then
            h.untracked = true
            sink.arrow(nil)
        end
    end
end

local function Watch(newSink)
    sink = newSink
    if frame or type(_G.CreateFrame) ~= "function" then return end
    frame = _G.CreateFrame("Frame")
    frame:RegisterEvent("USER_WAYPOINT_UPDATED")
    frame:RegisterEvent("NAVIGATION_DESTINATION_REACHED")
    frame:RegisterEvent("SUPER_TRACKING_CHANGED")
    frame:SetScript("OnEvent", OnEvent)
end

local spec = {
    key = "game", label = "Game waypoint", order = 4,
    caps = { marks = false, arrow = false, arrival = true },
    available = Available,
    show = function(point)
        local mapID, x, y = Plain.Number(point.mapID), Plain.Number(point.x), Plain.Number(point.y)
        if not (mapID and x and y) or not Plain.Flag(_G.C_Map.CanSetUserWaypointOnMap(mapID)) then return nil end
        local h = { mapID = mapID, x = x, y = y }
        if current then Release(current) end
        current = h
        _G.C_Map.SetUserWaypoint(_G.UiMapPoint.CreateFromCoordinates(mapID, x, y))
        if _G.C_SuperTrack and _G.C_SuperTrack.SetSuperTrackedUserWaypoint then
            _G.C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        return h
    end,
    valid = Valid,
    remove = Clear,
    clearArrow = function(h) Clear(h or current) end,
    arrowEmpty = function()
        if current and current.arrived then return true end
        return not (type(_G.C_Map) == "table" and _G.C_Map.HasUserWaypoint and Plain.Flag(_G.C_Map.HasUserWaypoint()))
    end,
    watch = Watch,
}

ns.GameProvider = spec
Wp.Register(spec)
