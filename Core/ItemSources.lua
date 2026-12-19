local _, ns = ...

local IS = {}
ns.ItemSources = IS

IS.VENDOR_LINES = 3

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

function IS.PickDrop(npcIds, objectIds, getNPC, getObject)
    return PickFrom(npcIds, getNPC, "npc") or PickFrom(objectIds, getObject, "object")
end

function IS.ItemDrop(itemId, db)
    if not (itemId and db and db.QueryItemSingle) then return nil end
    return IS.PickDrop(db.QueryItemSingle(itemId, "npcDrops"), db.QueryItemSingle(itemId, "objectDrops"),
        function(id) return db:GetNPC(id) end, function(id) return db.GetObject and db:GetObject(id) end)
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, ...)
    if ok then return value end
end

local function List(v)
    return type(v) == "table" and v or {}
end

local function Text(v)
    v = ns.Plain.Text(v)
    return v ~= "" and v or nil
end

local function Modules()
    if not ns.QuestieReady() then return nil end
    local loader = _G.QuestieLoader
    if type(loader) ~= "table" then return nil end
    local db, zones = Try(loader.ImportModule, loader, "QuestieDB"), Try(loader.ImportModule, loader, "ZoneDB")
    if type(db) ~= "table" or type(db.QueryItemSingle) ~= "function" or type(db.GetNPC) ~= "function" then return nil end
    return db, type(zones) == "table" and zones or nil
end

local function Zone(areaId, zones)
    if type(areaId) ~= "number" then return nil end
    local map = _G.C_Map
    local mapID = zones and Try(zones.GetUiMapIdByAreaId, zones, areaId)
    local info = type(mapID) == "number" and map and Try(map.GetMapInfo, mapID)
    return type(info) == "table" and Text(info.name) or map and Text(Try(map.GetAreaInfo, areaId)) or nil
end

local function Named(name, zone)
    return zone and ("%s (%s)"):format(name, zone) or name
end

function IS.Questie(itemId)
    local db, zones = Modules()
    if not db then return nil end
    local function Entity(get, id)
        local data = Try(get, db, id)
        return type(data) == "table" and data or nil
    end
    local function Npc(id) return Entity(db.GetNPC, id) end
    local function Object(id) return Entity(db.GetObject, id) end
    local found = { vendors = {}, quests = {} }
    local seen, hostile = {}, {}
    for _, id in ipairs(List(Try(db.QueryItemSingle, itemId, "vendors"))) do
        local npc = Npc(id)
        local name = npc and Text(npc.name)
        if name and not seen[name] then
            seen[name] = true
            local list = npc.friendly == false and hostile or found.vendors
            list[#list + 1] = { name = name, text = Named(name, Zone(npc.zoneID, zones)) }
        end
    end
    if #found.vendors == 0 then found.vendors = hostile end
    table.sort(found.vendors, function(a, b) return a.text < b.text end)
    local ok, drop = pcall(IS.PickDrop, List(Try(db.QueryItemSingle, itemId, "npcDrops")),
        List(Try(db.QueryItemSingle, itemId, "objectDrops")), Npc, Object)
    local name = ok and type(drop) == "table" and Text(drop.name)
    if name then
        local source = drop.npc and Npc(drop.npc) or drop.object and Object(drop.object)
        found.drop = { text = Named(name, source and Zone(source.zoneID, zones)), others = drop.others or 0, object = drop.object ~= nil }
    end
    for _, id in ipairs(List(Try(db.QueryItemSingle, itemId, "questRewards"))) do
        local quest = Text(Try(db.QueryQuestSingle, id, "name"))
        if quest and not seen[quest] then
            seen[quest] = true
            found.quests[#found.quests + 1] = quest
        end
    end
    return found
end

local function Side()
    return type(_G.UnitFactionGroup) == "function" and ns.Plain.Text(_G.UnitFactionGroup("player")) or nil
end

local function Known(mapID)
    local Wp = ns.Waypoints
    return type(mapID) == "number" and Wp ~= nil and Wp.MapKnown(mapID) == true
end

local function Spot(data, zones, npcId)
    local spawns = List(data.spawns)
    local areas = {}
    for area in pairs(spawns) do
        if type(area) == "number" then areas[#areas + 1] = area end
    end
    table.sort(areas, function(a, b)
        if (a == data.zoneID) ~= (b == data.zoneID) then return a == data.zoneID end
        return a < b
    end)
    for _, area in ipairs(areas) do
        local spawn = List(spawns[area])[1]
        local mapID = zones and Try(zones.GetUiMapIdByAreaId, zones, area)
        if type(spawn) == "table" and type(spawn[1]) == "number" and type(spawn[2]) == "number" and spawn[1] >= 0 and spawn[2] >= 0
            and Known(mapID) then
            return { mapID = mapID, x = spawn[1] / 100, y = spawn[2] / 100 }
        end
    end
    local hint = npcId and List(List(ns.Data).RepHints)[npcId]
    local e = type(hint) == "table" and hint.entrance
    if type(e) == "table" and type(e.x) == "number" and type(e.y) == "number" and Known(e.mapID) then
        return { mapID = e.mapID, x = e.x, y = e.y, via = Text(e.name) }
    end
end

function IS.Points(itemId)
    local db, zones = Modules()
    if not db then return nil end
    local out, seen = {}, {}
    local function Npc(id)
        local data = Try(db.GetNPC, db, id)
        return type(data) == "table" and data or nil
    end
    local function Add(verb, data, npcId)
        local name = data and Text(data.name)
        if not name or seen[name] then return end
        seen[name] = true
        local spot = Spot(data, zones, npcId)
        if not spot then return end
        spot.name = spot.via and (name .. " via " .. spot.via) or name
        spot.text = verb .. Named(name, Zone(data.zoneID, zones))
        out[#out + 1] = spot
    end
    local side = Side()
    for _, entry in ipairs(IS.Catalog(itemId)) do
        local source = entry.source
        if not (type(source) == "table" and (source.kind == "quest" or source.kind == "drop")) then
            for _, v in ipairs(List(List(List(ns.Data).RepRewardVendors)[entry.faction])) do
                if type(v) == "table" and type(v.npc) == "number" and (v.side == nil or v.side == side) then Add("Sold by ", Npc(v.npc), v.npc) end
            end
        end
    end
    local friendly, hostile = {}, {}
    for _, id in ipairs(List(Try(db.QueryItemSingle, itemId, "vendors"))) do
        local npc = Npc(id)
        if npc and Text(npc.name) then
            local list = npc.friendly == false and hostile or friendly
            list[#list + 1] = { id = id, npc = npc }
        end
    end
    if #friendly == 0 then friendly = hostile end
    table.sort(friendly, function(a, b)
        if a.npc.name ~= b.npc.name then return a.npc.name < b.npc.name end
        return a.id < b.id
    end)
    for _, v in ipairs(friendly) do Add("Sold by ", v.npc, v.id) end
    local ok, drop = pcall(IS.PickDrop, List(Try(db.QueryItemSingle, itemId, "npcDrops")), List(Try(db.QueryItemSingle, itemId, "objectDrops")), Npc,
        function(id)
            local data = Try(db.GetObject, db, id)
            return type(data) == "table" and data or nil
        end)
    if ok and type(drop) == "table" then
        local data = drop.npc and Npc(drop.npc) or drop.object and Try(db.GetObject, db, drop.object)
        if type(data) == "table" then Add(drop.object and "Contained in " or "Dropped by ", data, drop.npc) end
    end
    return out
end

local function Sellers(list)
    local side, names = Side(), {}
    for _, v in ipairs(List(list)) do
        if type(v) == "table" and type(v.name) == "string" and (v.side == nil or v.side == side) then names[#names + 1] = v.name end
    end
    return names
end

local function RaceFree(races, faction, itemId)
    local race = type(_G.UnitRace) == "function" and ns.Plain.Text(select(2, _G.UnitRace("player"))) or nil
    for _, token in ipairs(List(List(List(races)[faction])[itemId])) do
        if race and token == race then return true end
    end
    return false
end

function IS.Catalog(itemId)
    local data, Rep, out = ns.Data or {}, ns.Reputation, {}
    for faction, byStanding in pairs(List(data.RepRewards)) do
        for standing, items in pairs(List(byStanding)) do
            for _, id in ipairs(List(items)) do
                if id == itemId then out[#out + 1] = { faction = faction, standing = standing } end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.faction ~= b.faction then return a.faction < b.faction end
        return a.standing < b.standing
    end)
    for _, entry in ipairs(out) do
        local standing = Rep and Rep.STANDINGS[entry.standing] and Rep.TierLabel(entry.standing)
        local name = Rep and Rep.FactionName(entry.faction) or ("Faction " .. entry.faction)
        if standing and RaceFree(data.RepRewardRaces, entry.faction, itemId) then standing = "any standing for your race" end
        entry.where = standing and ("%s, %s"):format(name, standing) or name
        entry.source = List(List(data.RepRewardSources)[entry.faction])[itemId]
        entry.vendors = Sellers(List(data.RepRewardVendors)[entry.faction])
    end
    return out
end

local function More(n, one, many)
    if n <= 0 then return "" end
    return " and " .. (n == 1 and one or many:format(n))
end

function IS.Lines(itemId)
    local lines, listed = {}, {}
    local function Add(text, color) lines[#lines + 1] = { text, color or "white" } end
    for _, entry in ipairs(IS.Catalog(itemId)) do
        local source = entry.source
        if type(source) == "table" and source.kind == "quest" then
            Add(("Quest reward: %s (%s)"):format(Text(source.name) or ("Quest " .. tostring(source.quest)), entry.where))
        elseif type(source) == "table" and source.kind == "drop" then
            Add(("World drop (%s)"):format(entry.where))
        elseif entry.vendors[1] then
            for _, name in ipairs(entry.vendors) do listed[name] = true end
            Add(("Sold by %s%s (%s)"):format(entry.vendors[1], More(#entry.vendors - 1, "1 more", "%d more"), entry.where))
        end
    end
    local found = IS.Questie(itemId)
    if found then
        local shown, left = 0, 0
        for _, v in ipairs(found.vendors) do
            if not listed[v.name] then
                if shown < IS.VENDOR_LINES then
                    shown = shown + 1
                    Add("Sold by " .. v.text)
                else
                    left = left + 1
                end
            end
        end
        if left > 0 then Add(("and %d more"):format(left), "grey") end
        local drop = found.drop
        if drop then
            Add((drop.object and "Contained in " or "Dropped by ") .. drop.text .. More(drop.others, "1 other", "%d others"))
        end
        if found.quests[1] then Add("Quest reward: " .. found.quests[1] .. More(#found.quests - 1, "1 more", "%d more")) end
    end
    if #lines > 0 then return lines end
    if found or ns.QuestieReady() then
        Add("Source unknown.", "grey")
    elseif ns.QuestieLoaded() then
        Add("Questie is still loading.", "grey")
    else
        Add("Install Questie to see where it comes from.", "grey")
    end
    return lines
end
