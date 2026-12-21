local _, ns = ...

local Src = {}
ns.RouteSources = Src

local TV = ns.RouteTravel
local DEFAULT_WORDS = {
    noun = { "turn-in", "turn-ins" }, verb = "Turn in", windowTitle = "Quest Route", empty = "Nothing to turn in.",
    refreshTip = "Route your turn-ins again.", finishedText = "Refresh routes your next turn-ins.",
    stopIcon = "questActive",
}
local MIXED_NOUN, MIXED_TIP = { "stop", "stops" }, "Route your stops again."
local SPEC_FIELDS = { "title", "order", "collect", "count", "hidden", "done", "questLog", "noun", "empty", "verb", "windowTitle", "refreshTip", "finishedText", "stopIcon", "rowIcon", "ended", "hint", "preview" }

local sources = {}

local function LocationKey(stop)
    return tostring(stop.mapID) .. ":" .. math.floor((stop.x or 0) * 1000 + 0.5) .. ":" .. math.floor((stop.y or 0) * 1000 + 0.5)
end

function Src.Merge(lists)
    local merged, byLocation, seen, partial = {}, {}, {}, {}
    for _, list in ipairs(lists) do
        for _, stop in ipairs(list) do
            local key = LocationKey(stop)
            local into = byLocation[key]
            if not into then
                into = {}
                for field, value in pairs(stop) do into[field] = value end
                into.quests, into.questIds, into.levels, into.sourceKeys = {}, {}, {}, {}
                seen[into] = {}
                byLocation[key] = into
                merged[#merged + 1] = into
            end
            for k, id in ipairs(stop.questIds or {}) do
                if not seen[into][id] then
                    seen[into][id] = true
                    into.questIds[#into.questIds + 1] = id
                    into.levels[#into.questIds] = (stop.levels and stop.levels[k]) or false
                    into.quests[#into.quests + 1] = stop.quests and stop.quests[k] or ("Quest " .. id)
                    local sourceKey = stop.sourceKeys and stop.sourceKeys[k]
                    if sourceKey then into.sourceKeys[#into.questIds] = sourceKey else partial[into] = true end
                end
            end
        end
    end
    for into in pairs(partial) do into.sourceKeys = nil end
    return merged
end

function Src.Register(key, spec)
    local source = { key = key, refresh = spec.refresh == true or nil }
    for _, field in ipairs(SPEC_FIELDS) do source[field] = spec[field] end
    source.title, source.order = spec.title or key, spec.order or 0
    source.dedup = type(spec.dedup) == "string" and spec.dedup or key
    sources[key] = source
end

function Src.Words(keys)
    local source = keys and #keys == 1 and sources[keys[1]] or nil
    local words = {}
    for field, default in pairs(DEFAULT_WORDS) do words[field] = source and source[field] or default end
    if keys and #keys > 1 then words.noun, words.refreshTip = MIXED_NOUN, MIXED_TIP end
    return words, source
end
function Src.Get(key)
    return sources[key]
end

function Src.All()
    local list = {}
    for _, source in pairs(sources) do list[#list + 1] = source end
    return list
end

function Src.List()
    local list = {}
    for _, source in pairs(sources) do
        if not source.hidden then list[#list + 1] = { key = source.key, title = source.title, order = source.order } end
    end
    table.sort(list, function(x, y)
        if x.order ~= y.order then return x.order < y.order end
        return x.key < y.key
    end)
    return list
end

function Src.Collect(keys, carry, routedKeys)
    local lists, unknown, failed, off, failedKeys, reasons = {}, 0, {}, {}, {}, {}
    for _, key in ipairs(keys) do
        local source = sources[key]
        if source and not ns.RouteMix.Enabled(key) then
            off[#off + 1] = source.title
        elseif source then
            local good, stops, missing, kept = ns.Async.Try(source.collect)
            if good and stops == nil and type(missing) == "string" then
                reasons[#reasons + 1] = (carry or routedKeys and routedKeys[key]) and type(kept) == "string" and kept or missing
                failedKeys[#failedKeys + 1] = key
            elseif good and type(stops) == "table" then
                local tagged = {}
                for i, stop in ipairs(stops) do
                    local copy = {}
                    for field, value in pairs(stop) do copy[field] = value end
                    copy.sourceKeys = {}
                    for k = 1, #(stop.questIds or {}) do copy.sourceKeys[k] = key end
                    tagged[i] = copy
                end
                lists[#lists + 1] = tagged
                unknown = unknown + (tonumber(missing) or 0)
            else
                failed[#failed + 1] = source.title
                failedKeys[#failedKeys + 1] = key
                local handler = _G.geterrorhandler
                if handler then handler()(stops) end
            end
        end
    end
    local merged, count = Src.Merge(lists), 0
    for _, stop in ipairs(merged) do
        count = count + #stop.questIds
    end
    return merged, unknown, count, failed, off, failedKeys, reasons
end

function Src.NewRows(key, stops, limit, detail)
    limit = limit or math.huge
    local routed, rows = ns.RouteMix.Routed(key), {}
    for _, stop in ipairs(stops) do
        if #rows >= limit then break end
        local fresh = 0
        for _, id in ipairs(stop.questIds or {}) do
            if not routed[id] then fresh = fresh + 1 end
        end
        if fresh > 0 then rows[#rows + 1] = { name = stop.name or "?", detail = detail(stop, fresh) } end
    end
    return rows
end

local previewReported = {}

function Src.Preview(key, limit)
    local source = sources[key]
    if not (source and source.preview and ns.RouteMix.Enabled(key)) then return nil end
    limit = limit or math.huge
    local good, rows = xpcall(function() return source.preview(limit) end, function(err)
        if previewReported[key] then return end
        previewReported[key] = true
        local handler = _G.geterrorhandler
        if handler then handler()(err) end
    end)
    if good and type(rows) == "table" then return rows end
    return nil
end

function Src.WaypointSteps(mode, hasOldRoute)
    local steps = {}
    if hasOldRoute then steps[#steps + 1] = "remove-route" end
    if mode ~= "add" and mode ~= "replace" then return steps end
    if mode == "replace" then steps[#steps + 1] = "clear-all" end
    steps[#steps + 1] = "add"
    return steps
end

local function Plural(n, one, many)
    return n == 1 and one or many
end

local function Snapshot(legs)
    local snap = {}
    for i, leg in ipairs(legs) do snap[i] = { leg, leg.done } end
    return snap
end

local function Intact(snap, legs)
    if #snap ~= #legs then return false end
    for i, entry in ipairs(snap) do
        if legs[i] ~= entry[1] or legs[i].done ~= entry[2] then return false end
    end
    return true
end

local function SameRoute(plan, legs)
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

local PLAN_JOB = "KLH_RoutePlan"
local plans = {}

local function PlanningChanged()
    local RP = ns.RoutePlanner
    if RP and RP.Redraw then RP.Redraw() end
    if ns.Hub then ns.Hub.Refresh() end
end

function Src.Planning()
    return #plans > 0 or ns.Async.Running(PLAN_JOB)
end

-- One plan at a time, in order: a plan started while another runs waits for it.
function Src.Queue(fn)
    plans[#plans + 1] = fn
    if ns.Async.Running(PLAN_JOB) then return end
    PlanningChanged()
    ns.Async.Run(PLAN_JOB, function()
        while plans[1] do
            local good, err = ns.Async.Try(table.remove(plans, 1))
            if not good then
                local handler = _G.geterrorhandler
                if handler then handler()(err) end
            end
        end
    end, PlanningChanged)
end

function Src.CancelPlans()
    local was = Src.Planning()
    wipe(plans)
    ns.Async.Cancel(PLAN_JOB)
    if was then PlanningChanged() end
end

function Src.PlanSources(keys, settings, done, getSettings, opts)
    settings, opts = settings or {}, opts or {}
    local Mix, RP, St = ns.RouteMix, ns.RoutePlanner, ns.RouteState
    local seen = RP.Seen and RP.Seen()
    local g = Mix.Gather(keys, opts)
    local adding, planKeys, stops, unknown, failed, off, fresh = g.adding, g.planKeys, g.stops, g.unknown, g.failed, g.off, g.fresh
    local words = Src.Words(planKeys)
    local noun = words.noun
    local function Noun(n) return Plural(n, noun[1], noun[2]) end
    local readFailed = #failed > 0 and ("Couldn't read quests from %s."):format(table.concat(failed, ", ")) or nil
    if #g.reasons > 0 then readFailed = (readFailed and readFailed .. " " or "") .. table.concat(g.reasons, " ") end
    local offText
    if #off > 0 then offText = ("Switched off: %s."):format(table.concat(off, ", ")) end
    local message, started
    if adding and fresh == 0 then
        message = "Nothing new to add to the route."
        if unknown > 0 then
            message = message .. (" %d %s %s no known location."):format(unknown, Plural(unknown, noun[1], noun[2]), unknown == 1 and "has" or "have")
        end
    else
        local plan = Mix.Cap(TV.Plan(stops, { hearth = settings.useHearth, teleports = settings.useTeleports }))
        plan.count, plan.unknown = plan.count + unknown, plan.unknown + unknown
        if g.recollect and SameRoute(plan, St.legs) then
            Mix.SetLeftOut(plan.leftOut)
            St.SetMeta(planKeys)
            St.Save()
            message = "The route is unchanged."
            if plan.unknown > 0 then
                message = message .. (" %d %s %s no known location."):format(plan.unknown, Noun(plan.unknown), plan.unknown == 1 and "has" or "have")
            end
            if plan.leftOut > 0 then message = message .. (" %d %s left out."):format(plan.leftOut, Plural(plan.leftOut, "stop", "stops")) end
        elseif plan.count == 0 then
            message = readFailed or (offText and "Nothing routed.") or words.empty
            readFailed = nil
        elseif #plan.route == 0 then
            local n = plan.count
            if plan.unknown == n then
                message = n == 1 and ("No known location for the 1 %s."):format(noun[1]) or ("No known location for any of the %d %s."):format(n, noun[2])
            else
                message = n == 1 and ("Can't reach the 1 %s from here."):format(noun[1]) or ("Can't reach any of the %d %s from here."):format(n, noun[2])
            end
        else
            local oldKeys, snapshot = St.Meta().keys, Snapshot(St.legs)
            St.SetMeta(planKeys)
            if Mix.Guard(RP.Start, plan, { waypoints = settings.waypoints or "add" }) then
                Mix.SetLeftOut(plan.leftOut)
                started = true
                if seen ~= (RP.Seen and RP.Seen()) then RP.SweepDone() end
            else
                St.SetMeta(oldKeys)
                message = "Couldn't start the route."
                if not Intact(snapshot, St.legs) then
                    RP.Abort()
                    message = message .. " The old route was stopped."
                end
            end
            if started then
                local total = plan.total
                local time = total < 60 and "under a minute" or ("about %d min"):format(math.ceil(total / 60))
                message = ("Route to %d %s, %s."):format(plan.routed, Noun(plan.routed), time)
                if plan.unreachable > 0 then message = message .. (" %d %s can't be reached."):format(plan.unreachable, Noun(plan.unreachable)) end
                if plan.unknown > 0 then
                    message = message .. (" %d %s %s no known location."):format(plan.unknown, Noun(plan.unknown), plan.unknown == 1 and "has" or "have")
                end
                if plan.leftOut > 0 then message = message .. (" %d %s left out."):format(plan.leftOut, Plural(plan.leftOut, "stop", "stops")) end
            end
        end
        if plan.count == 0 and #failed == 0 and #g.reasons == 0 and not RP.Active() then ns.CharData("turnInRoute").route = nil end
    end
    if offText then message = message .. " " .. offText end
    if readFailed then message = message .. " " .. readFailed end
    Mix.SetMessage(message)
    if done then done(message, started) end
    return message, started
end
