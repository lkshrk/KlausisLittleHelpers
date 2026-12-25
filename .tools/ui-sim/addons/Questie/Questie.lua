-- The quests of Quests.lua behind the functions KLH calls; world positions come from the client like HereBeDragons does it.
local FELWOOD = 361
local QUESTS, NPCS, MAPS = KLHSimQuests.quests, KLHSimQuests.npcs, KLHSimQuests.maps

local function Done(id) return C_QuestLog.IsQuestFlaggedCompleted(id) end

local function Field(id, field)
    local quest = QUESTS[id]
    if not quest then return nil end
    if field == "startedBy" then return { { quest.from } } end
    if field == "finishedBy" then return { { quest.to } } end
    return quest[field]
end

local function Blocked(quest)
    if not quest then return true end
    local one = not quest.preQuestSingle
    for _, id in ipairs(quest.preQuestSingle or {}) do one = one or Done(id) end
    for _, id in ipairs(quest.preQuestGroup or {}) do one = one and Done(id) end
    return not one
end

local pointers = {}
for id in pairs(QUESTS) do pointers[id] = 1 end

local modules = {
    QuestieDB = {
        QuestPointers = pointers,
        DoableStates = { AVAILABLE = 0, COMPLETED = 1, QUEST_LOG = 2, NO_PREQUESTSINGLE = 7 },
        QueryQuest = function(id, fields)
            if not QUESTS[id] then return nil end
            local out = {}
            for i, field in ipairs(fields) do out[i] = Field(id, field) end
            return out
        end,
        QueryQuestSingle = Field,
        QueryItemSingle = function(_, field) return field == "vendors" and { 11557 } or nil end,
        IsDoableVerbose = function(id)
            if Done(id) then return "Unavailable: Completed", true, 1 end
            if Blocked(QUESTS[id]) then return "Unavailable: Pre-quest", true, 7 end
            return "Available", false, 0
        end,
        IsComplete = function(id) return id == KLHSimQuests.complete and 1 or 0 end,
        GetQuest = function(id)
            local quest = QUESTS[id]
            return quest and { Id = id, name = quest.name, Starts = { NPC = { quest.from } }, Finisher = { NPC = { quest.to } } }
        end,
        GetNPC = function(_, id)
            local npc = NPCS[id]
            return npc and { name = npc.name, spawns = { [npc.area] = { { npc.x, npc.y } } } }
        end,
        GetObject = function() return nil end,
    },
    ZoneDB = { GetUiMapIdByAreaId = function(_, area) return MAPS[area] end },
    DistanceUtils = {
        GetNearestFinisherOrStarter = function(from)
            local npc = from and from.NPC and NPCS[from.NPC[1]]
            if not npc then return end
            return { npc.x, npc.y }, npc.area, npc.name
        end,
    },
    QuestieProfessions = {},
}

local function Corner(map, x, y)
    local instance, at = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if not at then return end
    local top, left = at:GetXY()
    return left, top, instance
end

local HBD = {}
function HBD:GetWorldCoordinatesFromZone(x, y, map) return Corner(map, x, y) end
function HBD:GetZoneCoordinatesFromWorld(x, y, map)
    local left, top = Corner(map, 0, 0)
    local right, bottom = Corner(map, 1, 1)
    if not (left and right) then return end
    return (left - x) / (left - right), (top - y) / (top - bottom)
end
function HBD:GetZoneCoordinatesFromWorldInstance(x, y, _, map) return self:GetZoneCoordinatesFromWorld(x, y, map) end
function HBD:GetPlayerWorldPosition() return Corner(MAPS[FELWOOD], 0.5, 0.5) end
function HBD:GetPlayerZone() return MAPS[FELWOOD] end
function HBD:GetPlayerZonePosition() return 0.5, 0.5, MAPS[FELWOOD] end
function HBD:GetAllMapIDs()
    local ids = {}
    for _, map in pairs(MAPS) do ids[#ids + 1] = map end
    for map = 1411, 1458 do if C_Map.GetMapInfo(map) then ids[#ids + 1] = map end end
    return ids
end
function HBD:GetWorldDistance(_, x1, y1, x2, y2) return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end
modules.HBD = HBD

QuestieLoader = { ImportModule = function(_, name)
    modules[name] = modules[name] or {}
    return modules[name]
end }
Questie = { started = true }
