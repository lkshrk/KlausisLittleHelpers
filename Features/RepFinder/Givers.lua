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

local function AtEntrance(name, hint)
    local e = hint and hint.entrance
    if not (e and e.mapID and e.x and e.y) then return nil end
    return { name = name or "?", zone = e.name, mapID = e.mapID, x = e.x, y = e.y, via = e.name }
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
        if not npc then return nil end
        for area, spawns in pairs(type(npc.spawns) == "table" and npc.spawns or {}) do
            giver = SpawnGiver(npc.name, area, spawns[1], uiMap)
            if giver then break end
        end
        giver = giver or AtEntrance(npc.name, R.HintFor({ npcId = npcId }))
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

local function SpawnCount(spawns)
    local n = 0
    for _, points in pairs(type(spawns) == "table" and spawns or {}) do n = n + #points end
    return n
end

local function PickFrom(ids, get, key)
    local best, bestCount
    for _, id in ipairs(ids or {}) do
        local data = get(id)
        local count = data and SpawnCount(data.spawns)
        if count and (not best or count > bestCount or (count == bestCount and id < best)) then best, bestCount = id, count end
    end
    if not best then return nil end
    local picked = get(best)
    local name = picked and picked.name
    local seen, others = {}, 0
    for _, id in ipairs(ids) do
        local data = get(id)
        local other = data and data.name
        if other and other ~= name and not seen[other] then seen[other], others = true, others + 1 end
    end
    return { [key] = best, name = name, others = others }
end

function R.PickDrop(npcIds, objectIds, getNPC, getObject)
    return PickFrom(npcIds, getNPC, "npc") or PickFrom(objectIds, getObject, "object")
end

function R.ItemDrop(itemId, db)
    if not (itemId and db and db.QueryItemSingle) then return nil end
    return R.PickDrop(db.QueryItemSingle(itemId, "npcDrops"), db.QueryItemSingle(itemId, "objectDrops"),
        function(id) return db:GetNPC(id) end, function(id) return db.GetObject and db:GetObject(id) end)
end

local function PlaceOf(p)
    local known = p.mapID and p.x and p.y
    return { place = p.name, name = p.name, zone = p.zone, via = p.entrance, instanceID = p.instanceID,
        mapID = known and p.mapID or nil, x = known and p.x or nil, y = known and p.y or nil }
end

function R.DropOf(drop, getNPC, nearest, uiMap)
    if drop and type(drop.place) == "table" and drop.place.name then return PlaceOf(drop.place) end
    if not (drop and (drop.npc or drop.object)) then return nil end
    local starts = drop.npc and { NPC = { drop.npc } } or { GameObject = { drop.object } }
    local found = NpcOf(starts, getNPC, nearest, uiMap) or {}
    found.npcId, found.object, found.others = drop.npc, drop.object, drop.others
    found.name = drop.name or found.name
    return found
end

function R.HintFor(giver)
    local hints = ns.Data.RepHints
    return giver and giver.npcId and hints and hints[giver.npcId] or nil
end
