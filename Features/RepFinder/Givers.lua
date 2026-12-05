local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R

local function ZoneName(mapID, areaId)
    local info = _G.C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    if info and info.name then return info.name end
    local area = _G.C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaId)
    if type(area) == "string" and area ~= "" then return area end
end

local function SpawnGiver(name, areaId, spawn, uiMap)
    local mapID = areaId and uiMap(areaId)
    if not (mapID and type(spawn) == "table" and type(spawn[1]) == "number" and type(spawn[2]) == "number") then return nil end
    if spawn[1] < 0 or spawn[2] < 0 then return nil end
    return { name = name or "?", zone = ZoneName(mapID, areaId), mapID = mapID, x = spawn[1] / 100, y = spawn[2] / 100 }
end

local function NpcIdOf(npcs, name, getNPC)
    if not (npcs and npcs[1]) then return nil end
    if npcs[2] then
        for _, id in ipairs(npcs) do
            local npc = getNPC(id)
            if npc and npc.name == name then return id end
        end
    end
    return npcs[1]
end

local function NpcOf(starts, getNPC, nearest, uiMap)
    if not starts then return nil end
    local spawn, areaId, name = nearest(starts)
    local giver = SpawnGiver(name, areaId, spawn, uiMap)
    if not giver then
        local npcId = starts.NPC and starts.NPC[1]
        local npc = npcId and getNPC(npcId)
        if not (npc and type(npc.spawns) == "table") then return nil end
        for area, spawns in pairs(npc.spawns) do
            giver = SpawnGiver(npc.name, area, spawns[1], uiMap)
            if giver then break end
        end
        if not giver then return nil end
    end
    giver.npcId = NpcIdOf(starts.NPC, giver.name, getNPC)
    if not giver.zone then
        local hint = R.HintFor(giver)
        giver.zone = hint and hint.entrance and hint.entrance.name or "Unknown zone"
    end
    return giver
end

function R.GiverOf(quest, getNPC, nearest, uiMap)
    return NpcOf(quest and quest.Starts, getNPC, nearest, uiMap)
end

function R.FinisherOf(quest, getNPC, nearest, uiMap)
    return NpcOf(quest and quest.Finisher, getNPC, nearest, uiMap)
end

function R.HintFor(giver)
    local hints = ns.Data.RepHints
    return giver and giver.npcId and hints and hints[giver.npcId] or nil
end
