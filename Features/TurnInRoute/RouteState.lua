local _, ns = ...

local St = {}
ns.RouteState = St

local POINT_FIELDS = { "kind", "name", "zone", "mapID", "x", "y", "wx", "wy", "instance", "instanceID", "raid" }

St.legs = {}
local legs = St.legs
local meta = {}
function St.SetMeta(keys)
    meta = { keys = keys and CopyTable(keys) }
end
function St.Meta()
    return meta
end
local routeStart
local useWaypoints = false

local function CharData()
    return ns.CharData("turnInRoute")
end

function St.Start()
    return routeStart
end

function St.SetStart(point)
    routeStart = point
end

function St.Waypoints()
    return useWaypoints
end

function St.SetWaypoints(on)
    useWaypoints = on
end

function St.Saved()
    return CharData().route
end

function St.SavedPoint(point)
    local copy = {}
    for _, field in ipairs(POINT_FIELDS) do copy[field] = point[field] end
    return copy
end

local savedSteps = setmetatable({}, { __mode = "k" })

-- A step changes after planning only in these flags, so its copy is kept until one of them does.
local function SavedStep(step)
    local copy = savedSteps[step]
    if copy and copy.passed == step.passed and copy.passedBy == step.passedBy and copy.taken == step.taken then return copy end
    local SavedPoint = St.SavedPoint
    copy = {
        kind = step.kind, spellID = step.spellID, from = SavedPoint(step.from), to = SavedPoint(step.to),
        hops = step.hops and CopyTable(step.hops), passed = step.passed, passedBy = step.passedBy, taken = step.taken,
        path = step.path and CopyTable(step.path),
    }
    savedSteps[step] = copy
    return copy
end

local savedLegs = setmetatable({}, { __mode = "k" })

local function SavedStop(stop)
    local SavedPoint = St.SavedPoint
    local copy = SavedPoint(stop)
    copy.quests, copy.questIds = CopyTable(stop.quests), CopyTable(stop.questIds)
    copy.levels = stop.levels and CopyTable(stop.levels)
    copy.sourceKeys = stop.sourceKeys and CopyTable(stop.sourceKeys)
    copy.hint = stop.hint
    copy.entrance = stop.entrance and SavedPoint(stop.entrance)
    return copy
end

-- A stop changes after planning only by losing quests or by new lists, which the kept references and count catch.
local function SavedLeg(leg)
    local stop, kept = leg.stop, savedLegs[leg]
    local fresh = not kept or kept.questIds ~= stop.questIds or kept.n ~= #stop.questIds or kept.quests ~= stop.quests
        or kept.levels ~= stop.levels or kept.sourceKeys ~= stop.sourceKeys or kept.entry.time ~= leg.time
        or kept.entry.number ~= leg.number or #kept.entry.steps ~= #leg.steps
    local steps = {}
    for i, step in ipairs(leg.steps) do
        steps[i] = SavedStep(step)
        if not fresh and steps[i] ~= kept.entry.steps[i] then fresh = true end
    end
    if fresh then
        kept = { questIds = stop.questIds, n = #stop.questIds, quests = stop.quests, levels = stop.levels, sourceKeys = stop.sourceKeys,
            entry = { number = leg.number, stop = SavedStop(stop), steps = steps, time = leg.time } }
        savedLegs[leg] = kept
    end
    return kept.entry
end

function St.Save()
    if not routeStart then
        CharData().route = nil
        return
    end
    local saved = { start = St.SavedPoint(routeStart), legs = {}, waypoints = useWaypoints, keys = meta.keys and CopyTable(meta.keys) }
    for _, leg in ipairs(legs) do
        if not leg.done then saved.legs[#saved.legs + 1] = SavedLeg(leg) end
    end
    CharData().route = saved
end
