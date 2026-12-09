local _, ns = ...

local Src = {}
ns.RouteSources = Src

local TV = ns.RouteTravel
local DEFAULT_WORDS = {
    noun = { "turn-in", "turn-ins" }, verb = "Turn in", windowTitle = "Quest Route", empty = "Nothing to turn in.",
    refreshTip = "Route your turn-ins again.", finishedText = "Refresh routes your next turn-ins.",
    stopIcon = "questActive",
}
local SPEC_FIELDS = { "title", "order", "collect", "hidden", "done", "noun", "empty", "verb", "windowTitle", "refreshTip", "finishedText", "stopIcon" }

local sources = {}

local function LocationKey(stop)
    return tostring(stop.mapID) .. ":" .. math.floor((stop.x or 0) * 1000 + 0.5) .. ":" .. math.floor((stop.y or 0) * 1000 + 0.5)
end

function Src.Merge(lists)
    local merged, byLocation = {}, {}
    for _, list in ipairs(lists) do
        for _, stop in ipairs(list) do
            local key = LocationKey(stop)
            local into = byLocation[key]
            if not into then
                into = {}
                for field, value in pairs(stop) do into[field] = value end
                into.quests, into.questIds, into.levels = {}, {}, {}
                byLocation[key] = into
                merged[#merged + 1] = into
            end
            for k, id in ipairs(stop.questIds or {}) do
                into.questIds[#into.questIds + 1] = id
                into.levels[#into.questIds] = (stop.levels and stop.levels[k]) or false
                into.quests[#into.quests + 1] = stop.quests and stop.quests[k] or ("Quest " .. id)
            end
        end
    end
    return merged
end

function Src.Register(key, spec)
    local source = { key = key, refresh = spec.refresh == true or nil }
    for _, field in ipairs(SPEC_FIELDS) do source[field] = spec[field] end
    source.title, source.order = spec.title or key, spec.order or 0
    sources[key] = source
end

function Src.Words(keys)
    local source = keys and #keys == 1 and sources[keys[1]] or nil
    local words = {}
    for field, default in pairs(DEFAULT_WORDS) do words[field] = source and source[field] or default end
    return words, source
end
function Src.Get(key)
    return sources[key]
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

function Src.Collect(keys)
    local lists, unknown, failed = {}, 0, {}
    for _, key in ipairs(keys) do
        local source = sources[key]
        if source then
            local good, stops, missing = pcall(source.collect)
            if good and type(stops) == "table" then
                lists[#lists + 1] = stops
                unknown = unknown + (tonumber(missing) or 0)
            else
                failed[#failed + 1] = source.title
                local handler = _G.geterrorhandler
                if handler then handler()(stops) end
            end
        end
    end
    local merged, count = Src.Merge(lists), 0
    for _, stop in ipairs(merged) do count = count + #stop.questIds end
    return merged, unknown, count, failed
end

function Src.WaypointSteps(mode, hasOldRoute)
    local steps = {}
    if hasOldRoute then steps[#steps + 1] = "remove-route" end
    if mode ~= "add" and mode ~= "replace" then return steps end
    if mode == "replace" then steps[#steps + 1] = "clear-all" end
    steps[#steps + 1] = "add"
    return steps
end

function Src.PlanSources(keys, settings, done, getSettings)
    settings = settings or {}
    local words = Src.Words(keys)
    local noun = words.noun
    local stops, unknown, _, failed = Src.Collect(keys)
    local function Noun(n) return n == 1 and noun[1] or noun[2] end
    local plan = TV.Plan(stops, { hearth = settings.useHearth, teleports = settings.useTeleports })
    plan.count, plan.unknown = plan.count + unknown, plan.unknown + unknown
    local message, started
    local readFailed = #failed > 0 and ("Couldn't read quests from %s."):format(table.concat(failed, ", ")) or nil
    if plan.count == 0 then
        message = readFailed or words.empty
        if not ns.RoutePlanner.Active() then ns.RoutePlanner.ShowEmpty(keys, readFailed) end
        readFailed = nil
    elseif #plan.route == 0 then
        local n = plan.count
        if plan.unknown == n then
            message = n == 1 and ("No known location for the 1 %s."):format(noun[1]) or ("No known location for any of the %d %s."):format(n, noun[2])
        else
            message = n == 1 and ("Can't reach the 1 %s from here."):format(noun[1]) or ("Can't reach any of the %d %s from here."):format(n, noun[2])
        end
    else
        local mode = settings.waypoints or "add"
        ns.RouteState.SetMeta(keys)
        ns.RoutePlanner.Start(plan, { waypoints = mode })
        local total = plan.total
        local time = total < 60 and "under a minute" or ("about %d min"):format(math.ceil(total / 60))
        message = ("Route to %d %s, %s."):format(plan.routed, Noun(plan.routed), time)
        if plan.unreachable > 0 then message = message .. (" %d %s can't be reached."):format(plan.unreachable, Noun(plan.unreachable)) end
        if plan.unknown > 0 then
            message = message .. (" %d %s %s no known location."):format(plan.unknown, Noun(plan.unknown), plan.unknown == 1 and "has" or "have")
        end
        started = true
    end
    if plan.count == 0 and #failed == 0 and not ns.RoutePlanner.Active() then ns.CharData("turnInRoute").route = nil end
    if readFailed then message = message .. " " .. readFailed end
    if done then done(message, started) end
    return message, started
end
