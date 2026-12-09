local _, ns = ...

local Mix = {}
ns.RouteMix = Mix

Mix.STOP_CAP = 25

local function Handler(err)
    local handler = _G.geterrorhandler
    if handler then handler()(err) end
end

local function Store()
    return ns.CharData("turnInRoute")
end

function Mix.Enabled(key)
    local off = Store().sourcesOff
    return not (off and off[key])
end

function Mix.SetEnabled(key, on)
    local store = Store()
    if on then
        if store.sourcesOff then store.sourcesOff[key] = nil end
    else
        store.sourcesOff = store.sourcesOff or {}
        store.sourcesOff[key] = true
    end
end

function Mix.Count(key)
    local source = ns.RouteSources.Get(key)
    if not source or not source.count or not Mix.Enabled(key) then return nil end
    local good, n = xpcall(function() return Mix.Batch(source.count) end, Handler)
    if good and type(n) == "number" then return n end
    return nil
end

function Mix.Cap(plan)
    local route, cap = plan.route, Mix.STOP_CAP
    plan.leftOut, plan.leftOutQuests = math.max(#route - cap, 0), 0
    for i = #route, cap + 1, -1 do
        plan.leftOutQuests = plan.leftOutQuests + #route[i].stop.quests
        route[i] = nil
    end
    plan.routed = plan.routed - plan.leftOutQuests
    local total = 0
    for _, leg in ipairs(route) do total = total + leg.time end
    plan.total = total
    return plan
end

function Mix.LeftOut()
    return Store().leftOut or 0
end

local batch, restoring
local reported = {}

function Mix.Restoring()
    return restoring == true
end

function Mix.SetRestoring(on)
    restoring = on
end

function Mix.Guard(fn, ...)
    local args = { ... }
    return xpcall(function() return fn(unpack(args)) end, function(err) Handler(err); return err end)
end

function Mix.Batch(fn, ...)
    if batch then return fn(...) end
    batch = {}
    local results = { Mix.Guard(fn, ...) }
    batch = nil
    if results[1] then return unpack(results, 2) end
end

function Mix.Memo(name, fn)
    if not batch then return fn() end
    if batch[name] == nil then batch[name] = fn() end
    return batch[name]
end

local function Judge(key, id)
    local source = ns.RouteSources.Get(key)
    if source and source.done then
        local good, done = xpcall(function() return source.done(id) end, function(err)
            if reported[key] then return end
            reported[key] = true
            Handler(err)
        end)
        return good and done == true
    end
    return ns.Plain.Flag(C_QuestLog.IsQuestFlaggedCompleted(id))
end

function Mix.IsDone(stop, k, keys)
    local id = stop.questIds[k]
    local own = stop.sourceKeys and stop.sourceKeys[k]
    if own then return Judge(own, id) end
    if type(keys) ~= "table" or #keys == 0 then return Judge(nil, id) end
    for _, key in ipairs(keys) do
        if not Judge(key, id) then return false end
    end
    return true
end

function Mix.QuestLogDriven(stop, k, keys)
    local own = stop.sourceKeys and stop.sourceKeys[k]
    if own then
        local source = ns.RouteSources.Get(own)
        return not (source and source.questLog == false)
    end
    for _, key in ipairs(keys or {}) do
        local source = ns.RouteSources.Get(key)
        if source and source.questLog == false then return false end
    end
    return true
end

function Mix.Sweep(legs, keys)
    local hits = {}
    Mix.Batch(function()
        for _, leg in ipairs(legs) do
            local stop = leg.stop
            if not leg.done then
                for k, id in ipairs(stop.questIds) do
                    if Mix.IsDone(stop, k, keys) then
                        hits[#hits + 1] = { id, stop.sourceKeys and stop.sourceKeys[k], leg }
                    end
                end
            end
        end
    end)
    return hits
end

function Mix.CleanSaved(stop, savedKeys)
    local keys = stop.sourceKeys
    if type(keys) == "table" and #keys == #stop.questIds then
        for _, key in ipairs(keys) do
            if type(key) ~= "string" then keys = nil; break end
        end
    else
        keys = nil
    end
    if not keys and type(savedKeys) == "table" and #savedKeys == 1 and type(savedKeys[1]) == "string" then
        keys = {}
        for k = 1, #stop.questIds do keys[k] = savedKeys[1] end
    end
    stop.sourceKeys = keys
end

function Mix.SetLeftOut(n)
    Store().leftOut = (n or 0) > 0 and n or nil
end

local lastMessage

function Mix.SetMessage(message)
    lastMessage = message
end

function Mix.LastMessage()
    return lastMessage
end

function Mix.Union(old, new)
    local keys, seen = {}, {}
    for _, list in ipairs({ old or {}, new or {} }) do
        for _, key in ipairs(list) do
            if not seen[key] then seen[key] = true; keys[#keys + 1] = key end
        end
    end
    return keys
end

local function Remaining(legs, wanted)
    local stops = {}
    for _, leg in ipairs(legs) do
        if not leg.done then
            local stop = leg.stop
            local copy = {}
            for field, value in pairs(stop) do
                if type(value) ~= "table" then copy[field] = value end
            end
            copy.entrance, copy.hint = stop.entrance, stop.hint
            copy.quests, copy.questIds, copy.levels, copy.sourceKeys = {}, {}, {}, stop.sourceKeys and {}
            for k, id in ipairs(stop.questIds) do
                local own = stop.sourceKeys and stop.sourceKeys[k]
                if not wanted or wanted(own) then
                    copy.questIds[#copy.questIds + 1] = id
                    copy.quests[#copy.questIds] = stop.quests[k]
                    copy.levels[#copy.questIds] = (stop.levels and stop.levels[k]) or false
                    if copy.sourceKeys then copy.sourceKeys[#copy.questIds] = own end
                end
            end
            if #copy.questIds > 0 then stops[#stops + 1] = copy end
        end
    end
    return stops
end

function Mix.Carry(_, legs, failedKeys)
    local unloaded = {}
    for _, key in ipairs(failedKeys or {}) do unloaded[key] = true end
    return Remaining(legs, function(own) return own ~= nil and unloaded[own] == true end)
end

local function Group(key)
    local source = ns.RouteSources and ns.RouteSources.Get(key)
    return source and source.dedup or key
end

local function EachRouted(key, visit)
    for _, leg in ipairs(ns.RouteState and ns.RouteState.legs or {}) do
        local keys = leg.stop.sourceKeys
        for k, id in ipairs(not leg.done and keys and leg.stop.questIds or {}) do
            if keys[k] and Group(keys[k]) == Group(key) and visit(id) then break end
        end
    end
end

function Mix.Routed(key)
    local ids = {}
    EachRouted(key, function(id) ids[id] = true end)
    return ids
end

function Mix.RoutedStops(key)
    local n = 0
    EachRouted(key, function() n = n + 1; return true end)
    return n
end

function Mix.NewStops(key, stops)
    local routed, n = Mix.Routed(key), 0
    for _, stop in ipairs(stops) do
        for _, id in ipairs(stop.questIds or {}) do
            if not routed[id] then n = n + 1; break end
        end
    end
    return n
end

function Mix.Ended()
    for _, source in ipairs(ns.RouteSources.All()) do
        if source.ended then Mix.Guard(source.ended) end
    end
end

function Mix.Join(stops, legs, keys, only)
    local existing = Remaining(legs)
    local routed = {}
    for _, stop in ipairs(existing) do
        for k, id in ipairs(stop.questIds) do
            routed[id] = routed[id] or {}
            local own = stop.sourceKeys and stop.sourceKeys[k]
            for _, key in ipairs(own and { own } or keys or {}) do routed[id][Group(key)] = true end
        end
    end
    local fresh, kept = 0, {}
    for _, stop in ipairs(stops) do
        local copy = {}
        for field, value in pairs(stop) do copy[field] = value end
        copy.quests, copy.questIds, copy.levels, copy.sourceKeys = {}, {}, {}, {}
        for k, id in ipairs(stop.questIds) do
            local own = stop.sourceKeys and stop.sourceKeys[k]
            if not (own and routed[id] and routed[id][Group(own)]) then
                if not only or only[own] then fresh = fresh + 1 end
                copy.questIds[#copy.questIds + 1] = id
                copy.quests[#copy.questIds] = stop.quests and stop.quests[k] or ("Quest " .. id)
                copy.levels[#copy.questIds] = (stop.levels and stop.levels[k]) or false
                copy.sourceKeys[#copy.questIds] = own
            end
        end
        if #copy.questIds > 0 then
            kept[#kept + 1] = copy
        end
    end
    return ns.RouteSources.Merge({ existing, kept }), fresh
end

function Mix.Unique(stops)
    local seen, kept = {}, {}
    for _, stop in ipairs(stops) do
        local copy = {}
        for field, value in pairs(stop) do copy[field] = value end
        copy.quests, copy.questIds, copy.levels, copy.sourceKeys = {}, {}, {}, stop.sourceKeys and {}
        for k, id in ipairs(stop.questIds) do
            local own = stop.sourceKeys and stop.sourceKeys[k]
            local group = own and Group(own)
            if not (group and seen[id] and seen[id][group]) then
                if group then seen[id] = seen[id] or {}; seen[id][group] = true end
                copy.questIds[#copy.questIds + 1] = id
                copy.quests[#copy.questIds] = stop.quests and stop.quests[k] or ("Quest " .. id)
                copy.levels[#copy.questIds] = (stop.levels and stop.levels[k]) or false
                if copy.sourceKeys then copy.sourceKeys[#copy.questIds] = own end
            end
        end
        if #copy.questIds > 0 then kept[#kept + 1] = copy end
    end
    return kept
end

function Mix.Gather(keys, opts)
    local Src, St = ns.RouteSources, ns.RouteState
    local adding = opts.add and ns.RoutePlanner.Active()
    local meta = St.Meta().keys
    local g = { adding = adding, planKeys = adding and Mix.Union(meta, keys) or keys, fresh = 0 }
    g.recollect = adding and Mix.LeftOut() > 0
    local routedKeys = {}
    for _, key in ipairs(adding and meta or {}) do routedKeys[key] = true end
    local stops, failedKeys
    stops, g.unknown, _, g.failed, g.off, failedKeys, g.reasons = Src.Collect(g.recollect and g.planKeys or keys, opts.carry, routedKeys)
    if adding then
        local wanted = {}
        for _, key in ipairs(keys) do wanted[key] = true end
        local joined
        joined, g.fresh = Mix.Join(stops, St.legs, meta, wanted)
        if g.recollect then
            local held = {}
            for _, key in ipairs(failedKeys) do held[#held + 1] = key end
            for _, key in ipairs(g.planKeys) do
                if not Mix.Enabled(key) then held[#held + 1] = key end
            end
            local flat = Mix.Carry(g.planKeys, St.legs, held)
            for _, stop in ipairs(stops) do flat[#flat + 1] = stop end
            stops = Src.Merge({ Mix.Unique(flat) })
        else
            stops = joined
        end
    elseif opts.carry then
        stops = Src.Merge({ Mix.Carry(keys, St.legs, failedKeys), stops })
    end
    g.stops = stops
    return g
end

function Mix.Snapshot(legs)
    local snap = {}
    for i, leg in ipairs(legs) do snap[i] = { leg, leg.done } end
    return snap
end

function Mix.Intact(snap, legs)
    if #snap ~= #legs then return false end
    for i, entry in ipairs(snap) do
        if legs[i] ~= entry[1] or legs[i].done ~= entry[2] then return false end
    end
    return true
end

function Mix.SameRoute(plan, legs)
    local function Set(stops)
        local set, n = {}, 0
        for _, stop in ipairs(stops) do
            for k, id in ipairs(stop.questIds) do
                set[id .. "|" .. tostring(stop.sourceKeys and stop.sourceKeys[k] or "")] = true
                n = n + 1
            end
        end
        return set, n
    end
    local planned, remaining = {}, {}
    for _, leg in ipairs(plan.route) do planned[#planned + 1] = leg.stop end
    for _, leg in ipairs(legs) do
        if not leg.done then remaining[#remaining + 1] = leg.stop end
    end
    local a, na = Set(planned)
    local b, nb = Set(remaining)
    if na ~= nb then return false end
    for key in pairs(a) do
        if not b[key] then return false end
    end
    return true
end

local queued

function Mix.Add(keys, done)
    queued = queued or { keys = {}, dones = {} }
    queued.keys = Mix.Union(queued.keys, keys)
    if done then queued.dones[#queued.dones + 1] = done end
    ns.UI.Defer("KLH_RouteAdd", function()
        local job = queued
        if not job then return end
        queued = nil
        local last = #job.dones
        xpcall(function()
            ns.RoutePlanner.PlanSources(job.keys, ns.GetSettings("TurnInRoute"), function(message, started)
                for i, fn in ipairs(job.dones) do Mix.Guard(fn, message, started, i < last) end
            end, function() return ns.GetSettings("TurnInRoute") end, { add = true })
        end, function(err) Handler(err); return err end)
    end)
end
