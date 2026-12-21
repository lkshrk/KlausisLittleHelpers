local _, ns = ...

local Wp = ns.Waypoints
local FROM = "KlausisLittleHelpers"
local METHODS = { "AddWaypoint", "RemoveWaypoint", "IsValidWaypoint", "DefaultCallbacks", "SetCrazyArrow",
    "ClearCrazyArrowPoint", "IsCrazyArrowEmpty", "RegisterCallback" }

local sink, watched, listener = nil, nil, {}
local reported, arriving = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local own = setmetatable({}, { __mode = "k" })

local versionOk = {}

local function Supported(version)
    local known = versionOk[version or false]
    if known ~= nil then return known end
    local major, minor, suffix = tostring(version or ""):match("^v?(%d+)%.(%d+)%.%d+(.*)$")
    major, minor = tonumber(major), tonumber(minor)
    local channel = suffix and (suffix == "" or suffix == "-release" or suffix == "-beta" or suffix:match("^%-beta%.%d+$"))
    known = (channel and major and (major > 4 or (major == 4 and minor >= 4))) and true or false
    versionOk[version or false] = known
    return known
end

local function Available()
    local TomTom, addons = _G.TomTom, _G.C_AddOns
    if not TomTom then return false, "Install TomTom.", true end
    if not addons or type(addons.GetAddOnMetadata) ~= "function" then return false, "Update TomTom to 4.4.0 or newer." end
    if type(addons.IsAddOnLoaded) == "function" and not addons.IsAddOnLoaded("TomTom") then
        return false, "Update TomTom to 4.4.0 or newer."
    end
    local supported = Supported(addons.GetAddOnMetadata("TomTom", "Version"))
    if supported then
        for _, method in ipairs(METHODS) do
            if type(TomTom[method]) ~= "function" then supported = false; break end
        end
    end
    if supported then return true end
    return false, "Update TomTom to 4.4.0 or newer."
end

local function Valid(uid)
    return uid ~= nil and Available() and _G.TomTom:IsValidWaypoint(uid)
end

local function Own(point, title)
    for uid, r in pairs(own) do
        if r.mapID == point.mapID and r.x == point.x and r.y == point.y and r.title == title and Valid(uid) then
            return uid
        end
    end
end

local function Exists(point, title)
    local TomTom = _G.TomTom
    return TomTom and TomTom.WaypointExists and TomTom:WaypointExists(point.mapID, point.x, point.y, title) or false
end

local function Add(point, title, opts, crazy)
    local TomTom = _G.TomTom
    local o = { title = title, from = FROM, persistent = false, crazy = crazy }
    if opts.keepOnArrival then o.cleardistance = 0 end
    if opts.silent ~= nil then o.silent = opts.silent end
    if opts.world ~= nil then o.world = opts.world end
    o.callbacks = TomTom:DefaultCallbacks(o)
    for distance, callback in pairs(o.callbacks.distance) do
        o.callbacks.distance[distance] = function(event, uid, ...)
            arriving[uid] = true
            callback(event, uid, ...)
            arriving[uid] = nil
            if sink and not TomTom:IsValidWaypoint(uid) and not reported[uid] then
                reported[uid] = true
                sink.arrived(uid)
                sink.removed(uid)
            end
        end
    end
    local uid = TomTom:AddWaypoint(point.mapID, point.x, point.y, o)
    if type(uid) == "table" then own[uid] = { mapID = point.mapID, x = point.x, y = point.y, title = title } end
    return uid
end

local function SetArrow(uid)
    if not Valid(uid) then return false end
    _G.TomTom:SetCrazyArrow(uid, uid.arrivaldistance, uid.title)
    return true
end

local function Remove(uid)
    if own[uid] and Valid(uid) then pcall(_G.TomTom.RemoveWaypoint, _G.TomTom, uid) end
end

local function Watch(newSink)
    sink = newSink
    local TomTom = _G.TomTom
    if not TomTom or watched == TomTom or not TomTom.RegisterCallback then return end
    watched = TomTom
    TomTom.RegisterCallback(listener, "WaypointAdded", function(_, uid) sink.added(uid) end)
    TomTom.RegisterCallback(listener, "WaypointRemoved", function(_, uid)
        if arriving[uid] or reported[uid] then return end
        reported[uid] = true
        sink.removed(uid)
    end)
    TomTom.RegisterCallback(listener, "WaypointsReloaded", function() sink.reloaded() end)
    TomTom.RegisterCallback(listener, "ArrowTargetChanged", function(_, uid) sink.arrow(uid) end)
end

Wp.Register({
    key = "tomtom", label = "TomTom", arrowName = "TomTom", order = 1,
    caps = { marks = true, arrow = true, arrival = true },
    available = Available,
    show = function(point, title, opts)
        opts = opts or {}
        local wantArrow = opts.arrow ~= false
        if not Exists(point, title) then return Add(point, title, opts, wantArrow) end
        local uid = Own(point, title)
            or _G.TomTom:AddWaypoint(point.mapID, point.x, point.y, { title = title, from = FROM, persistent = false, crazy = false })
        if type(uid) ~= "table" then return nil end
        if wantArrow then SetArrow(uid) end
        return uid
    end,
    mark = function(point, title, opts)
        if not point.mapID then return nil end
        return Add(point, title, opts or {}, false)
    end,
    exists = function(point, title) return Exists(point, title) == true end,
    setArrow = SetArrow,
    remove = Remove,
    valid = Valid,
    clearArrow = function()
        local TomTom = _G.TomTom
        if not (TomTom and TomTom.ClearCrazyArrowPoint) then return end
        local suppress = TomTom.SuppressFeature and pcall(TomTom.SuppressFeature, TomTom, FROM, "arrow.setclosest")
        local cleared, err = pcall(TomTom.ClearCrazyArrowPoint, TomTom, false)
        if suppress then pcall(TomTom.ReleaseFeature, TomTom, FROM, "arrow.setclosest") end
        if not cleared then error(err, 0) end
    end,
    arrowEmpty = function() return _G.TomTom:IsCrazyArrowEmpty() end,
    clearAll = function()
        local uids = {}
        for uid in pairs(own) do uids[#uids + 1] = uid end
        for _, uid in ipairs(uids) do Remove(uid) end
    end,
    watch = Watch,
})
