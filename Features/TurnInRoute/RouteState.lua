local _, ns = ...

local St = {}
ns.RouteState = St

local POINT_FIELDS = { "kind", "name", "zone", "mapID", "x", "y", "wx", "wy", "instance", "instanceID", "raid" }

St.legs = {}
local legs = St.legs
local meta = { kind = "turnin" }
function St.SetMeta(keys, kind, faction)
    meta = { keys = keys and CopyTable(keys), kind = kind or "turnin", faction = faction }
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

function St.Save(shortestPath)
    if not routeStart then
        CharData().route = nil
        return
    end
    local SavedPoint = St.SavedPoint
    local saved = { start = SavedPoint(routeStart), legs = {}, waypoints = useWaypoints, shortestPath = shortestPath, keys = meta.keys and CopyTable(meta.keys), kind = meta.kind, faction = meta.faction }
    for _, leg in ipairs(legs) do
        if not leg.done then
            local stop = SavedPoint(leg.stop)
            stop.quests, stop.questIds = CopyTable(leg.stop.quests), CopyTable(leg.stop.questIds)
            stop.levels = leg.stop.levels and CopyTable(leg.stop.levels)
            stop.pickup = leg.stop.pickup
            stop.hint = leg.stop.hint
            stop.entrance = leg.stop.entrance and SavedPoint(leg.stop.entrance)
            local steps = {}
            for i, step in ipairs(leg.steps) do
                steps[i] = {
                    kind = step.kind, spellID = step.spellID, from = SavedPoint(step.from), to = SavedPoint(step.to),
                    hops = step.hops and CopyTable(step.hops), passed = step.passed, passedBy = step.passedBy,
                }
            end
            saved.legs[#saved.legs + 1] = { number = leg.number, stop = stop, steps = steps }
        end
    end
    CharData().route = saved
end
