charStore = {}
addon("Core/Core.lua"); addon("Core/Options.lua")
ns.IS_FOREVER = true
ns.UI = ns.UI or { Defer = function(_, fn) fn() end }
ns.CharData = function(key) charStore[key] = charStore[key] or {}; return charStore[key] end
coreSettings = ns.GetSettings
ns.GetSettings = function(key) if key == "Guidance" then return { provider = "auto" } end return coreSettings(key) end
for _, f in ipairs(assert(loadfile(".tools/tests/routefiles.lua"))()) do addon(f) end
addon("Features/TurnInRoute/TurnInRoute.lua")
RP = ns.RoutePlanner

touched = {}
function Stub(values)
    for k, v in pairs(values) do
        if touched[k] == nil then touched[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

function Points(scale)
    return {
        GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID then return x * scale, y * scale, 0 end end,
        GetPlayerWorldPosition = function() return 0, 0, 0 end,
        GetAllMapIDs = function() return {} end,
        GetZoneCoordinatesFromWorld = function() end,
    }
end

log, valid, nextUid = {}, {}, 0
registry = { [1] = {} }
TomTom = {
    AddWaypoint = function(_, mapID)
        nextUid = nextUid + 1
        local uid = { mapID, id = nextUid }
        valid[uid] = true
        registry[1][uid.id] = uid
        log[#log + 1] = "add"
        return uid
    end,
    RemoveWaypoint = function(_, uid) valid[uid] = nil; registry[1][uid.id] = nil; log[#log + 1] = "remove" end,
    IsValidWaypoint = function(_, uid) return valid[uid] == true end,
    waypoints = registry,
    DefaultCallbacks = function() return { distance = {} } end,
    SetCrazyArrow = function() log[#log + 1] = "arrow" end,
    RegisterCallback = function() end,
    IsCrazyArrowEmpty = function() return true end,
    ClearCrazyArrowPoint = function() end,
}
function Count(what)
    local n = 0
    for _, entry in ipairs(log) do if entry == what then n = n + 1 end end
    return n
end

completed, entries, timers = {}, {}, {}
canvas = { Child = {} }
frame = setmetatable({}, { __index = function() return function() end end })
bind = { name = "Inn Town", ready = true, count = 1, start = 0 }
now = 100
Stub({
    TomTom = TomTom, KLH_CharDB = {}, C_AddOns = { GetAddOnMetadata = function() return "v4.4.1-release" end }, KLH = ns, IsInInstance = function() return false end,
    WorldMapFrame = { IsShown = function() return false end, ScrollContainer = canvas, HookScript = function() end },
    C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
    CreateFrame = function() return frame end,
    hooksecurefunc = function() end,
    CopyTable = function(t) local copy = {} for k, v in pairs(t) do copy[k] = v end return copy end,
    wipe = function(t) for k in pairs(t) do t[k] = nil end return t end,
    C_QuestLog = {
        IsQuestFlaggedCompleted = function(id) return completed[id] == true end,
        GetLogIndexForQuestID = function() return nil end,
    },
    GetUnitSpeed = function() return 0, 7 end,
    IsMounted = function() return false end,
    GetTime = function() return now end,
    GetBindLocation = function() return bind.name end,
    C_Item = { GetItemCount = function() return bind.count end },
    C_Container = { GetItemCooldown = function() return bind.start, bind.duration or 0 end },
    C_SpellBook = { IsSpellKnown = function() return false end },
    UnitFactionGroup = function() return "Alliance" end,
    UnitOnTaxi = function() return false end,
    Enum = { UIMapType = { Continent = 2 }, FlightPathFaction = { Horde = 0, Alliance = 1, Neutral = 2 } },
    C_Map = {
        GetBestMapForUnit = function() return nil end,
        GetMapInfo = function(id) return { mapID = id, name = "Zone", mapType = 3, parentMapID = 0 } end,
    },
    C_TaxiMap = { GetTaxiNodesForMap = function() return {} end },
})
hbd = Points(1000)
turnInRefresh = 0
winOpts, view, shown = nil, nil, nil
ns.RouteWindow.Create = function(o)
    winOpts = o
    return { Render = function(_, v) view = v; entries = v.blocks end, SetTitle = function() end, Show = function() shown = true end,
        Hide = function() shown = false end, IsShown = function() return shown end }
end
printed = {}
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.Transports = {}
RP.Init({ hbd = hbd, onRefresh = function() turnInRefresh = turnInRefresh + 1 end })
winOpts.onRefresh()

function Point(kind, name, x, y)
    return { kind = kind, name = name, zone = "Zone", mapID = 1, x = x, y = y, wx = x * 1000, wy = y * 1000, instance = 0 }
end

function OldRoute()
    return {
        start = Point("start", "Start", 0.1, 0.1),
        legs = {
            {
                number = 1,
                stop = (function()
                    local stop = Point("stop", "Nia", 0.5, 0.5)
                    stop.quests, stop.questIds = { "Q1" }, { 1 }
                    return stop
                end)(),
                steps = {
                    { kind = "flight", from = Point("taxi", "A", 0.2, 0.2), to = Point("taxi", "B", 0.4, 0.4), hops = { 10, 20 } },
                    { kind = "ground", from = Point("taxi", "B", 0.4, 0.4), to = Point("stop", "Nia", 0.5, 0.5) },
                },
            },
            {
                number = 2,
                stop = (function()
                    local stop = Point("stop", "Bo", 0.7, 0.7)
                    stop.quests, stop.questIds = { "Q2" }, { 2 }
                    return stop
                end)(),
                steps = {
                    { kind = "flight", from = Point("taxi", "C", 0.6, 0.6), to = Point("taxi", "D", 0.65, 0.65), hops = { 30, 40 }, passed = true },
                },
            },
        },
    }
end

function Restore(route)
    charStore = { turnInRoute = { route = route } }
    RP.Restore()
end

function Cleanup()
    for k, savedGlobal in pairs(touched) do _G[k] = savedGlobal[1] end
end
