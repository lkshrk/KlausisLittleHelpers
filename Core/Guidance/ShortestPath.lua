local _, ns = ...

local Wp = ns.Waypoints
local Plain = ns.Plain

local OWNER = "KlausisLittleHelpers"
local REQUIRED = { "Navigate", "Cancel", "CurrentStop", "ObserveStops", "Subscribe", "Ended" }

local sink, current, watchedApi, unwaiting
local started, lastArrived = false, false
local cached, unwatchers = nil, {}

local function Probe()
    local root = _G.ShortestPathForever
    if not ns.IS_FOREVER or type(root) ~= "table" then return nil, "Install Shortest Path Forever.", true end
    local api = root.API
    if type(api) ~= "table" then return nil, "Update Shortest Path Forever." end
    if api.version ~= 2 then return nil, "Update Shortest Path Forever." end
    for _, name in ipairs(REQUIRED) do
        if type(api[name]) ~= "function" then return nil, "Update Shortest Path Forever." end
    end
    return api
end

local Attach

local function Raw()
    local root = ns.IS_FOREVER and _G.ShortestPathForever
    return type(root) == "table" and root.API
end

local function API()
    local read, raw = pcall(Raw)
    if read and raw and raw == cached then
        Attach(raw)
        return raw
    end
    local ok, api, reason, missing = pcall(Probe)
    if not ok then return nil, "Update Shortest Path Forever." end
    if api then
        cached = api
        Attach(api)
    end
    return api, reason, missing
end

local function Available()
    local api, reason, missing = API()
    if api then return true end
    return false, reason, missing
end

local function Stop(api)
    local ok, index, reason = pcall(api.CurrentStop, OWNER)
    if not ok then return nil, nil end
    return Plain.Number(index), Plain.Text(reason)
end

local function Release(h)
    if current == h then current = nil end
    if h.gone then return end
    h.gone = true
    if sink then sink.removed(h) end
end

local function StopWaiting()
    if unwaiting then unwaiting(); unwaiting = nil end
end

local function CancelOwned(api)
    local index = Stop(api)
    if not index or index < 1 then return false end
    local ok, cancelled = pcall(api.Cancel, OWNER)
    return ok and cancelled == true
end

-- A journey still loading is cancelled once it is known to be ours.
local function Clear(api)
    StopWaiting()
    local index, reason = Stop(api)
    if index then CancelOwned(api); return end
    if reason ~= "loading" then return end
    local ok, unsubscribe = pcall(api.Subscribe, function()
        local now, why = Stop(api)
        if now then CancelOwned(api) end
        if now or why ~= "loading" then StopWaiting() end
    end)
    if ok and type(unsubscribe) == "function" then unwaiting = unsubscribe end
end

local function Valid(h)
    if not h or h.gone or h.arrived or current ~= h or not h.sent then return false end
    local api = API()
    if not api then return false end
    return Stop(api) == 1
end

local function Show(point, title)
    local api = API()
    local mapID, x, y = Plain.Number(point.mapID), Plain.Number(point.x), Plain.Number(point.y)
    if not (api and mapID and mapID > 0 and mapID < math.huge and x and x >= 0 and x <= 1 and y and y >= 0 and y <= 1) then
        return nil
    end
    local h = { mapID = mapID, x = x, y = y }
    if current then Release(current) end
    StopWaiting()
    current = h
    started, lastArrived = true, false
    ns.UI.Defer("KLH_GuidanceSP", function()
        if h.gone or current ~= h then return end
        local live = API()
        local ok, accepted
        if live then ok, accepted = pcall(live.Navigate, OWNER, mapID, x, y, Plain.Text(title), "turnin") end
        if ok and accepted == true then
            h.sent = true
            local now = type(_G.GetTime) == "function" and Plain.Number(_G.GetTime())
            h.sentAt = now or nil
        else
            h.refused = true
            Release(h)
        end
    end)
    return h
end

local function Remove(h)
    if not h or h.gone or h ~= current then return end
    local api = API()
    if api and Valid(h) then CancelOwned(api) end
    Release(h)
end

local function ClearArrow(h)
    if h and (h.gone or h ~= current) then return end
    local api = API()
    if api then Clear(api) end
    local target = h or current
    if target then Release(target) end
end

local function OnArrived()
    local h = current
    if not (sink and h and h.sent and not h.gone and not h.arrived) then return end
    h.arrived, lastArrived = true, true
    sink.arrived(h)
    Release(h)
end

local function OnChanged()
    local h = current
    local api = API()
    if not (sink and h and h.sent and not h.gone and api) then return end
    lastArrived = false
    local ok, reason, at = pcall(api.Ended, OWNER)
    reason = ok and Plain.Text(reason) or nil
    at = ok and Plain.Number(at)
    if at and h.sentAt and at <= h.sentAt then return end
    if reason == "arrived" and not h.arrived then
        h.arrived = true
        sink.arrived(h)
    end
    if reason == "cancelled" or reason == "replaced" or reason == "arrived" then
        Release(h)
        sink.arrow(nil)
    end
end

Attach = function(api)
    if watchedApi == api then return end
    for _, undo in ipairs(unwatchers) do pcall(undo) end
    unwatchers = {}
    local observed, undoObserve = pcall(api.ObserveStops, OWNER, function(phase)
        if phase == "arrived" then OnArrived() end
    end)
    local subscribed, undoSubscribe = pcall(api.Subscribe, OnChanged)
    if observed and type(undoObserve) == "function" then unwatchers[#unwatchers + 1] = undoObserve end
    if subscribed and type(undoSubscribe) == "function" then unwatchers[#unwatchers + 1] = undoSubscribe end
    if observed and subscribed then watchedApi = api end
end

local function Watch(newSink)
    sink = newSink
    API()
end

local spec = {
    key = "shortestpath", label = "Shortest Path", arrowName = "Shortest Path", order = 2,
    caps = { marks = false, arrow = true, arrival = true },
    available = Available,
    show = Show,
    valid = Valid,
    remove = Remove,
    clearArrow = ClearArrow,
    arrowEmpty = function()
        if current and not current.gone then return false end
        if lastArrived then return true end
        local api = API()
        if not api then return true end
        return Stop(api) == nil
    end,
    watch = Watch,
    CancelStale = function()
        local api = API()
        if api and not started then Clear(api) end
    end,
}

ns.ShortestPathProvider = spec
Wp.Register(spec)
