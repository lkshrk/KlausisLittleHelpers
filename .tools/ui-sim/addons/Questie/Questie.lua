-- Made-up quests behind the functions KLH calls; world positions come from the client like HereBeDragons does it.
local FELWOOD, WINTERSPRING = 361, 618
local MAPS = { [FELWOOD] = 1448, [WINTERSPRING] = 1452 }
local TIMBERMAW = 576

local NPCS = {
    [8001] = { name = "Sim Giver", spawns = { [FELWOOD] = { { 50.9, 85.1 } } } },
    [8002] = { name = "Sim Finisher", spawns = { [WINTERSPRING] = { { 60.5, 37.9 } } } },
    [8003] = { name = "Sim Vendor", spawns = { [WINTERSPRING] = { { 61.2, 38.8 } } } },
}
local BY = { startedBy = { { 8001 } }, finishedBy = { { 8002 } } }
local QUESTS = {
    [90001] = { name = "Sim Errand", reputationReward = { { TIMBERMAW, 250 } } },
    [90002] = { name = "Sim Follow-up", reputationReward = { { TIMBERMAW, 350 } }, preQuestSingle = { 90001 } },
    [90003] = { name = "Sim Hand-in", reputationReward = { { TIMBERMAW, 50 } }, specialFlags = 1,
        objectives = { nil, nil, { { 21377 } } }, requiredSourceItems = { 21377 } },
    [90004] = { name = "Sim Delivery", reputationReward = { { TIMBERMAW, 500 } } },
}

local function Field(id, field)
    local quest = QUESTS[id]
    if not quest then return nil end
    if quest[field] ~= nil then return quest[field] end
    return BY[field]
end

local modules = {
    QuestieDB = {
        QuestPointers = { [90001] = 1, [90002] = 1, [90003] = 1, [90004] = 1 },
        DoableStates = { AVAILABLE = 0, COMPLETED = 1, QUEST_LOG = 2, NO_PREQUESTSINGLE = 7 },
        QueryQuest = function(id, fields)
            if not QUESTS[id] then return nil end
            local out = {}
            for i, field in ipairs(fields) do out[i] = Field(id, field) end
            return out
        end,
        QueryQuestSingle = Field,
        QueryItemSingle = function(_, field) return field == "vendors" and { 8003 } or nil end,
        IsDoableVerbose = function(id)
            if id == 90002 then return "Unavailable: Pre-quest", true, 7 end
            return "Available", false, 0
        end,
        IsComplete = function(id) return id == 90004 and 1 or 0 end,
        GetQuest = function(id)
            return QUESTS[id] and { Id = id, name = QUESTS[id].name, Starts = { NPC = { 8001 } }, Finisher = { NPC = { 8002 } } }
        end,
        GetNPC = function(_, id) return NPCS[id] end,
        GetObject = function() return nil end,
    },
    ZoneDB = { GetUiMapIdByAreaId = function(_, area) return MAPS[area] end },
    DistanceUtils = {
        GetNearestFinisherOrStarter = function(from)
            local npc = from and from.NPC and NPCS[from.NPC[1]]
            if not npc then return end
            local area, spawns = next(npc.spawns)
            return spawns[1], area, npc.name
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
function HBD:GetAllMapIDs() return { 1448, 1452 } end
function HBD:GetWorldDistance(_, x1, y1, x2, y2) return math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end
modules.HBD = HBD

QuestieLoader = { ImportModule = function(_, name)
    modules[name] = modules[name] or {}
    return modules[name]
end }
Questie = { started = true }
