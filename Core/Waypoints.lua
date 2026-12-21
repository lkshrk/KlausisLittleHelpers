local _, ns = ...

local Wp = {}
ns.Waypoints = Wp

local owners, order, pending, mapKnown = {}, {}, {}, {}

local providers, providerOwners, providerOrder = {}, {}, {}
local lastProvider, seeded = nil, false
local sorted

function Wp.Register(spec)
    assert(spec and spec.key and spec.caps, "Waypoints.Register needs key and caps")
    assert(type(spec.available) == "function" and type(spec.show) == "function",
        "Waypoints.Register needs available and show functions")
    if spec.caps.marks then
        assert(spec.mark and spec.exists and spec.setArrow and spec.clearAll,
            "a marks provider needs mark, exists, setArrow and clearAll")
    end
    if spec.caps.arrow then
        assert(type(spec.arrowEmpty) == "function" and type(spec.clearArrow) == "function",
            "an arrow provider needs arrowEmpty and clearArrow")
    end
    providers[spec.key] = spec
    sorted = nil
end

local function Sorted()
    if sorted then return sorted end
    sorted = {}
    for _, spec in pairs(providers) do sorted[#sorted + 1] = spec end
    table.sort(sorted, function(a, b)
        local oa, ob = a.order or 99, b.order or 99
        if oa ~= ob then return oa < ob end
        return a.key < b.key
    end)
    return sorted
end

function Wp.Providers()
    local rows = {}
    for _, spec in ipairs(Sorted()) do
        local ok, reason, missing = spec.available()
        rows[#rows + 1] = { key = spec.key, label = spec.label, available = ok and true or false, reason = reason,
            missing = not ok and missing == true }
    end
    return rows
end

local function Setting()
    local settings = ns.GetSettings and ns.GetSettings("Guidance")
    return settings and settings.provider or "auto"
end

function Wp.Provider()
    local chosen = providers[Setting()]
    if chosen and chosen.available() then return chosen end
    for _, spec in ipairs(Sorted()) do
        if spec.available() then return spec end
    end
    return nil
end

function Wp.Chosen()
    local key = Setting()
    if key == "auto" then return key, false end
    local spec = Wp.Provider()
    return key, not (spec and spec.key == key)
end

function Wp.Can(cap)
    local spec = Wp.Provider()
    return spec and spec.caps[cap] and true or false
end

function Wp.ManyMarksReason()
    local spec = Wp.Provider()
    if spec and spec.caps.marks then return nil end
    local update
    for _, other in ipairs(Sorted()) do
        if other.caps.marks then
            local ok, reason, missing = other.available()
            if ok then
                return (spec and spec.label or "No waypoint addon") .. " shows one waypoint at a time. Choose TomTom in the General settings."
            end
            if not missing then update = update or reason end
        end
    end
    return update or "Install TomTom to mark many places."
end

function Wp.OnProviderChanged(owner, fn)
    if not providerOwners[owner] then providerOrder[#providerOrder + 1] = owner end
    providerOwners[owner] = fn
end

function Wp.ProviderChanged()
    local new = Wp.Provider()
    local old = lastProvider
    lastProvider = new
    if not seeded then
        seeded = true
        return
    end
    if (old and old.key) == (new and new.key) then return end
    for _, owner in ipairs(providerOrder) do
        local ok, err = pcall(providerOwners[owner], old, new)
        if not ok then geterrorhandler()(err) end
    end
end

function Wp.Reason(key)
    local spec = providers[key]
    if not spec then return nil end
    local ok, reason = spec.available()
    if ok then return nil end
    return reason
end

local function Notify(owner)
    if pending[owner] then return end
    pending[owner] = true
    C_Timer.After(0, function()
        pending[owner] = nil
        owners[owner]()
    end)
end

local holds, held = {}, false

local function Changed()
    if next(holds) and not (InCombatLockdown and InCombatLockdown()) then held = true; return end
    for _, owner in ipairs(order) do Notify(owner) end
end

local function Release(key)
    holds[key] = nil
    if held and not next(holds) then
        held = false
        Changed()
    end
end

local listeners, listenerOrder = {}, {}

local function Dispatch(event, ...)
    for _, owner in ipairs(listenerOrder) do
        local fn = listeners[owner][event]
        if fn then
            local ok, err = pcall(fn, ...)
            if not ok then geterrorhandler()(err) end
        end
    end
end

local sink = {
    added = function(h) Changed(); Dispatch("added", h) end,
    removed = function(h) Changed(); Dispatch("removed", h) end,
    arrived = function(h) Dispatch("arrived", h) end,
    arrow = function(h) Dispatch("arrow", h) end,
    reloaded = function() Dispatch("reloaded") end,
}

-- A provider's addon may load after us, so watching is retried on every use.
local function WatchAll()
    for _, spec in ipairs(Sorted()) do
        if spec.watch and spec.available() then spec.watch(sink) end
    end
end

Wp.Watch = WatchAll

function Wp.Listen(owner, handlers)
    if not listeners[owner] then listenerOrder[#listenerOrder + 1] = owner end
    listeners[owner] = handlers
    WatchAll()
end

function Wp.OnChanged(owner, fn)
    if not owners[owner] then order[#order + 1] = owner end
    owners[owner] = fn
    WatchAll()
end

function Wp.MapKnown(mapID)
    mapID = ns.Plain.Number(mapID)
    if not mapID then return false end
    local known = mapKnown[mapID]
    if known == nil then
        local info = C_Map.GetMapInfo(mapID)
        if ns.Plain.IsSecret(info) then return true end
        known = info ~= nil
        mapKnown[mapID] = known
    end
    return known
end

function Wp.Unmarked(targets)
    WatchAll()
    local spec = Wp.Provider()
    if not (spec and spec.caps.marks) then return targets end
    local out = {}
    for _, t in ipairs(targets) do
        if not spec.exists(t, t.title) then out[#out + 1] = t end
    end
    return out
end

-- Calls each(item) for every item, as many a frame as fit, as the ns.Async job `key` (a new call replaces a running one).
-- Returns the sum of each's numbers in this frame; onDone(inline) runs at the end, inline when that was this frame.
-- OnChanged owners hear the job's marks once, when it ends.
function Wp.Spread(key, items, each, onDone)
    local count, inline = 0, true
    ns.Async.Cancel(key)
    holds[key] = true
    local function One(item)
        local n = each(item)
        if inline and type(n) == "number" then count = count + n end
    end
    -- The first item runs at once even when combat holds the job's first slice back.
    if items[1] ~= nil then
        local good, err = ns.Async.Try(One, items[1])
        if not good then
            local handler = _G.geterrorhandler and _G.geterrorhandler()
            if handler then handler(err) end
        end
    end
    ns.Async.Run(key, function()
        for i = 2, #items do
            One(items[i])
            ns.Async.Yield(true)
        end
    end, function()
        Release(key)
        if onDone then onDone(inline) end
    end)
    inline = false
    return count
end

function Wp.AddAll(targets, deferKey, onDone)
    assert(deferKey, "Waypoints.AddAll needs a deferKey")
    local inline = true
    ns.UI.Defer(deferKey, function()
        WatchAll()
        local spec = Wp.Provider()
        if not (spec and spec.caps.marks) then
            if onDone and not inline then onDone() end
            return
        end
        Wp.Spread("KLH_WaypointsAdd_" .. deferKey, targets, function(t)
            if Wp.Provider() == spec and not spec.exists(t, t.title) then spec.mark(t, t.title, {}) end
        end, function() if onDone and not inline then onDone() end end)
    end)
    inline = false
end

local function ArrowBusy(spec)
    local RP = ns.RoutePlanner
    if RP and RP.Active and RP.Active() then return true end
    return spec.caps.arrow and spec.arrowEmpty and not spec.arrowEmpty() or false
end

function Wp.Show(point, title, opts)
    assert(opts and opts.deferKey, "Waypoints.Show needs opts.deferKey")
    ns.UI.Defer(opts.deferKey, function()
        WatchAll()
        local spec = Wp.Provider()
        if spec then
            spec.show(point, title, { arrow = not ArrowBusy(spec) })
            ns.Print((title or "Waypoint") .. ": marked with " .. spec.label .. ".")
        else
            ns.Print("No waypoint addon or game waypoint available to mark " .. (title or "this place") .. ".")
        end
    end)
end
