local _, ns = ...

local TS = {}
ns.TurnInRouteSources = TS

local QuestieDB, ZoneDB, DistanceUtils
local lastWrits, writIds

local function CollectWrits()
    local counts = ns.WritState and ns.WritState.BagCounts and ns.WritState.BagCounts() or {}
    return ns.TurnInRoute.ReadyWrits(ns.Data.Writs or {}, function(id) return counts[id] or 0 end, function(id)
        return C_QuestLog.GetLogIndexForQuestID(id) ~= nil
    end)
end

function TS.EachCompleteQuest(isComplete, visit)
    local Plain = ns.Plain
    writIds = writIds or ns.TurnInRoute.WritQuestIds(ns.Data.Writs or {})
    local zone
    for i = 1, Plain.Number(C_QuestLog.GetNumQuestLogEntries()) or 0 do
        local info = Plain.Value(C_QuestLog.GetInfo(i))
        if info and Plain.Flag(info.isHeader) then
            zone = Plain.Text(info.title)
        else
            local id = info and Plain.Number(info.questID)
            if id and id > 0 and not writIds[id] and isComplete(id) then visit(info, id, zone) end
        end
    end
end

local function QuestieComplete(id)
    local complete = QuestieDB.IsComplete(id)
    return complete == 1 or complete == true
end

local function CollectTurnIns()
    local stops, unknown = {}, 0
    TS.EachCompleteQuest(QuestieComplete, function(info, id)
        local quest = QuestieDB.GetQuest(id)
        local spawn, areaId, name
        if quest and quest.Finisher then
            spawn, areaId, name = DistanceUtils.GetNearestFinisherOrStarter(quest.Finisher)
        end
        local mapID = spawn and areaId and ZoneDB:GetUiMapIdByAreaId(areaId)
        if mapID and spawn then
            stops[#stops + 1] = {
                name = name or "?", mapID = mapID, x = spawn[1] / 100, y = spawn[2] / 100,
                quests = { info.title or ("Quest " .. id) }, questIds = { id }, levels = { info.level or false },
            }
        else
            unknown = unknown + 1
        end
    end)
    return stops, unknown
end

function TS.LogComplete(id)
    return ns.Plain.Flag(C_QuestLog.IsComplete(id))
end

local function QuestCount()
    local routed, count = ns.RouteMix.Routed("quests"), 0
    TS.EachCompleteQuest(TS.LogComplete, function(_, id) if not routed[id] then count = count + 1 end end)
    return count
end

local function QuestPreview(limit)
    limit = limit or math.huge
    local routed, rows = ns.RouteMix.Routed("quests"), {}
    TS.EachCompleteQuest(TS.LogComplete, function(info, id, zone)
        if #rows >= limit or routed[id] then return end
        rows[#rows + 1] = { name = ns.Plain.Text(info.title) or ("Quest " .. id), detail = zone or "Quest log" }
    end)
    return rows
end

local function InLog(id)
    local index = C_QuestLog.GetLogIndexForQuestID(id)
    return ns.Plain.IsSecret(index) or index ~= nil
end

local function QuestDone(id)
    if InLog(id) then return false end
    if ns.RouteMix.Restoring() and (ns.Plain.Number(C_QuestLog.GetNumQuestLogEntries()) or 0) == 0 then
        return ns.Plain.Flag(C_QuestLog.IsQuestFlaggedCompleted(id))
    end
    return true
end

local function Bags()
    return ns.RouteMix.Memo("bags", function()
        return ns.WritState and ns.WritState.BagCounts and ns.WritState.BagCounts() or {}
    end)
end

local function ReadyStops()
    local writs = ns.Data.Writs
    if not writs then return nil end
    local counts = Bags()
    return ns.TurnInRoute.ReadyWrits(writs, function(id) return counts[id] or 0 end, InLog)
end

local function WritCount()
    local stops = ReadyStops()
    if not stops then return nil end
    lastWrits = ns.RouteMix.NewStops("writs", stops)
    return lastWrits
end

local function WritPreview(limit)
    local stops = ReadyStops()
    if not stops then return nil end
    return ns.RouteSources.NewRows("writs", stops, limit, function(stop) return stop.quests[1] end)
end

function TS.LastWrits()
    return lastWrits
end

TS.WritCount = WritCount

local writsByQuest, writsFrom

local function WritDone(id)
    if InLog(id) then return false end
    if writsByQuest == nil or writsFrom ~= ns.Data.Writs then
        writsByQuest, writsFrom = {}, ns.Data.Writs
        for _, writ in ipairs(ns.Data.Writs or {}) do
            if writsByQuest[writ.questID] == nil then writsByQuest[writ.questID] = writ.writID end
        end
    end
    local writID = writsByQuest[id]
    if not writID then return true end
    return (Bags()[writID] or 0) < 1
end

function TS.Register(modules)
    QuestieDB, ZoneDB, DistanceUtils = modules.QuestieDB, modules.ZoneDB, modules.DistanceUtils
    local RP = ns.RoutePlanner
    RP.RegisterSource("quests", { title = "Quests", order = 1, refresh = true, collect = CollectTurnIns, done = QuestDone, count = QuestCount, preview = QuestPreview })
    RP.RegisterSource("writs", { title = "Writs", order = 2, refresh = true, collect = CollectWrits, done = WritDone, count = WritCount, preview = WritPreview, questLog = false, rowIcon = "hubWrits" })
end
