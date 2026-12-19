addon("Core/Plain.lua"); addon("Core/Questie.lua"); addon("Core/Reputation.lua"); addon("Core/ItemSources.lua")
local IS = ns.ItemSources

local saved = {}
local function SetG(name, value)
    if not saved[name] then saved[name] = { rawget(_G, name) } end
    _G[name] = value
end

local function Texts(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = l[1] .. (l[2] == "grey" and " [grey]" or "") end
    return table.concat(out, " | ")
end

local NPCS = {
    [1] = { name = "Anna", zoneID = 10, spawns = { [10] = { { 1, 1 } } } },
    [2] = { name = "Bert", zoneID = 20, spawns = { [20] = { { 1, 1 }, { 2, 2 } } } },
    [3] = { name = "Cleo", zoneID = 99 },
    [4] = { name = "Dora", zoneID = 10 },
    [5] = { name = "Egon", zoneID = 10 },
    [6] = { name = "Hostile Hal", zoneID = 10, friendly = false },
    [7] = { name = "Anna", zoneID = 20 },
    [8] = { name = "Quartermaster", zoneID = 10 },
}
local OBJECTS = { [50] = { name = "Old Chest", zoneID = 20, spawns = { [20] = { { 1, 1 } } } } }
local ITEMS = {
    [100] = { vendors = { 2, 1 } },
    [101] = { vendors = { 5, 4, 3, 2, 1, 7, 6 } },
    [102] = { npcDrops = { 1, 2, 3 } },
    [103] = { objectDrops = { 50 } },
    [104] = { questRewards = { 900, 901, 902 } },
    [105] = {},
    [106] = { vendors = { 6 } },
    [107] = { vendors = { 2 }, npcDrops = { 1 }, questRewards = { 900 } },
    [108] = { vendors = "bad", npcDrops = { 404 }, questRewards = { 404 } },
    [200] = { vendors = { 8, 1 } },
}
local QUESTS = { [900] = "The First Task", [901] = "The Second Task", [902] = "The First Task" }
local queries, throw = 0, false
local db = {
    QueryItemSingle = function(id, key)
        queries = queries + 1
        if throw then error("boom") end
        return ITEMS[id] and ITEMS[id][key]
    end,
    QueryQuestSingle = function(id, key) return key == "name" and QUESTS[id] or nil end,
    GetNPC = function(_, id) return NPCS[id] end,
    GetObject = function(_, id) return OBJECTS[id] end,
}
local zones = { GetUiMapIdByAreaId = function(_, area) return ({ [10] = 1410, [20] = 1420 })[area] end }
local function Install(started)
    SetG("Questie", { started = started })
    SetG("QuestieLoader", { ImportModule = function(_, name) return ({ QuestieDB = db, ZoneDB = zones })[name] end })
end
SetG("C_Map", {
    GetMapInfo = function(id) return ({ [1410] = { name = "Elwynn" }, [1420] = { name = "Westfall" } })[id] end,
    GetAreaInfo = function(area) return area == 99 and "Deep Cave" or nil end,
})
SetG("UnitFactionGroup", function() return "Alliance" end)
SetG("C_Reputation", nil)
for i = 1, 8 do SetG("FACTION_STANDING_LABEL" .. i, nil) end

SetG("Questie", nil); SetG("QuestieLoader", nil)
eq(IS.Questie(100), nil, "nothing without Questie")
eq(Texts(IS.Lines(100)), "Install Questie to see where it comes from. [grey]")
Install(false)
eq(IS.Questie(100), nil); eq(Texts(IS.Lines(100)), "Questie is still loading. [grey]"); eq(queries, 0, "Questie is not asked before it started")
Install(true)

eq(Texts(IS.Lines(100)), "Sold by Anna (Elwynn) | Sold by Bert (Westfall)", "vendors by name, each with its zone")
eq(Texts(IS.Lines(101)), "Sold by Anna (Elwynn) | Sold by Bert (Westfall) | Sold by Cleo (Deep Cave) | and 2 more [grey]",
    "three vendor lines, one per name, friendly ones only, the area name without a map")
eq(Texts(IS.Lines(106)), "Sold by Hostile Hal (Elwynn)", "the other side's vendor when there is no other")
eq(Texts(IS.Lines(102)), "Dropped by Bert (Westfall) and 2 others", "the NPC with the most spawns")
ITEMS[102].npcDrops = { 2, 1 }
eq(Texts(IS.Lines(102)), "Dropped by Bert (Westfall) and 1 other")
ITEMS[102].npcDrops = { 2 }
eq(Texts(IS.Lines(102)), "Dropped by Bert (Westfall)")
eq(Texts(IS.Lines(103)), "Contained in Old Chest (Westfall)")
eq(Texts(IS.Lines(104)), "Quest reward: The First Task and 1 more", "quest names once")
eq(Texts(IS.Lines(105)), "Source unknown. [grey]"); eq(Texts(IS.Lines(999)), "Source unknown. [grey]")
eq(Texts(IS.Lines(107)), "Sold by Bert (Westfall) | Dropped by Anna (Elwynn) | Quest reward: The First Task", "vendors, then the drop, then quests")
eq(Texts(IS.Lines(108)), "Source unknown. [grey]", "malformed fields and ids without data give nothing")
for _, l in ipairs(IS.Lines(107)) do eq(l[2], "white") end

throw = true
eq(Texts(IS.Lines(100)), "Source unknown. [grey]", "a Questie error is swallowed")
throw = false
local getNpc = db.GetNPC
db.GetNPC = function() error("boom") end
eq(Texts(IS.Lines(107)), "Quest reward: The First Task", "an NPC lookup that throws drops only its lines")
db.GetNPC = nil
eq(IS.Questie(100), nil, "a QuestieDB without GetNPC is not used"); eq(Texts(IS.Lines(100)), "Source unknown. [grey]")
db.GetNPC = getNpc
local query = db.QueryQuestSingle
db.QueryQuestSingle = nil
eq(Texts(IS.Lines(104)), "Source unknown. [grey]", "no quest query, no quest line")
db.QueryQuestSingle = query
zones.GetUiMapIdByAreaId = nil
eq(Texts(IS.Lines(103)), "Contained in Old Chest", "no zone without the zone module")
zones.GetUiMapIdByAreaId = function(_, area) return ({ [10] = 1410, [20] = 1420 })[area] end

ns.Data.RepFactions = { { id = 70, name = "The Circle" }, { id = 71, name = "The Dawn" } }
ns.Data.RepRewards = { [70] = { [6] = { 200, 201 }, [8] = { 202 } }, [71] = { [5] = { 200, 203, 204 } }, [72] = { [7] = { 205 } } }
ns.Data.RepRewardVendors = {
    [70] = { { npc = 8, name = "Quartermaster" }, { npc = 9, name = "Horde Seller", side = "Horde" }, { npc = 10, name = "Second Seller", side = "Alliance" } },
    [71] = { { npc = 11, name = "Dawn Seller" } },
}
ns.Data.RepRewardSources = { [71] = { [203] = { kind = "quest", quest = 77, name = "A Good Deed" }, [204] = { kind = "drop" } } }
local catalog = IS.Catalog(200)
eq(#catalog, 2); eq(catalog[1].faction, 70); eq(catalog[1].where, "The Circle, Honored"); eq(table.concat(catalog[1].vendors, ","), "Quartermaster,Second Seller")
eq(Texts(IS.Lines(200)), "Sold by Quartermaster and 1 more (The Circle, Honored) | Sold by Dawn Seller (The Dawn, Friendly) | Sold by Anna (Elwynn)",
    "the catalog first; a Questie vendor the catalog names is not listed twice")
eq(Texts(IS.Lines(202)), "Sold by Quartermaster and 1 more (The Circle, Exalted)")
eq(Texts(IS.Lines(203)), "Quest reward: A Good Deed (The Dawn, Friendly)"); eq(Texts(IS.Lines(204)), "World drop (The Dawn, Friendly)")
eq(Texts(IS.Lines(205)), "Source unknown. [grey]", "a faction without listed vendors falls through to Questie")
do
    local savedRace = _G.UnitRace
    ns.Data.RepRewardRaces = { [70] = { [202] = { "Human" } } }
    _G.UnitRace = function() return "Human", "Human" end
    eq(Texts(IS.Lines(202)), "Sold by Quartermaster and 1 more (The Circle, any standing for your race)", "an exempt race buys at any standing")
    _G.UnitRace = function() return "Dwarf", "Dwarf" end
    eq(Texts(IS.Lines(202)), "Sold by Quartermaster and 1 more (The Circle, Exalted)", "another race needs the standing")
    _G.UnitRace = nil
    eq(Texts(IS.Lines(202)), "Sold by Quartermaster and 1 more (The Circle, Exalted)", "no race, the standing")
    _G.UnitRace, ns.Data.RepRewardRaces = savedRace, nil
end
do
    local function Points(id)
        local out = {}
        for i, p in ipairs(IS.Points(id)) do out[i] = ("%s@%d:%.2f,%.2f [%s]"):format(p.name, p.mapID, p.x, p.y, p.text) end
        return table.concat(out, " | ")
    end
    eq(IS.Points(100) and #IS.Points(100), 0, "no waypoint core, no known map, no point")
    local known = { [1410] = true, [1420] = true }
    ns.Waypoints = { MapKnown = function(id) return known[id] == true end }
    eq(Points(100), "Anna@1410:0.01,0.01 [Sold by Anna (Elwynn)] | Bert@1420:0.01,0.01 [Sold by Bert (Westfall)]", "vendors by name, at their first spawn")
    eq(Points(101), "Anna@1410:0.01,0.01 [Sold by Anna (Elwynn)] | Bert@1420:0.01,0.01 [Sold by Bert (Westfall)]",
        "one per name; vendors without a spawn and hostile ones are left out")
    eq(Points(102), "Bert@1420:0.01,0.01 [Dropped by Bert (Westfall)]", "the picked drop NPC")
    eq(Points(103), "Old Chest@1420:0.01,0.01 [Contained in Old Chest (Westfall)]", "or object")
    eq(Points(107), "Bert@1420:0.01,0.01 [Sold by Bert (Westfall)] | Anna@1410:0.01,0.01 [Dropped by Anna (Elwynn)]")
    eq(Points(104), "", "a quest reward has no point"); eq(Points(105), ""); eq(Points(106), "", "a hostile vendor without a spawn"); eq(Points(108), "")
    known[1420] = nil
    eq(Points(100), "Anna@1410:0.01,0.01 [Sold by Anna (Elwynn)]", "a map the client lacks gives no point")
    known[1420] = true
    NPCS[2].spawns[10] = { { 50, 60 } }
    eq(Points(100):match("Bert@%d+:[%d%.,]+"), "Bert@1420:0.01,0.01", "the NPC's own zone comes first")
    NPCS[2].zoneID = 10
    eq(Points(100):match("Bert@%d+:[%d%.,]+"), "Bert@1410:0.50,0.60")
    NPCS[2].zoneID, NPCS[2].spawns[10] = 20, nil
    NPCS[1].spawns[10][1] = { -1, -1 }
    eq(Points(100), "Bert@1420:0.01,0.01 [Sold by Bert (Westfall)]", "a spawn without map coordinates is none")
    ns.Data.RepHints = { [1] = { entrance = { mapID = 1420, x = 0.4, y = 0.5, name = "Cave Mouth" } } }
    eq(Points(100):match("^[^|]+"), "Anna via Cave Mouth@1420:0.40,0.50 [Sold by Anna (Elwynn)] ", "then the known entrance stands in")
    ns.Data.RepHints, NPCS[1].spawns[10][1] = nil, { 1, 1 }
    NPCS[8].spawns = { [10] = { { 30, 40 } } }
    eq(Points(201), "Quartermaster@1410:0.30,0.40 [Sold by Quartermaster (Elwynn)]", "a catalog vendor of the player's side, located through Questie")
    eq(Points(203), "", "a catalog quest reward has none")
    NPCS[8].spawns = nil
    throw = true
    eq(Points(100), "", "a failing Questie call gives no point and no error")
    throw = false
    Install(false)
    eq(IS.Points(100), nil, "nil until Questie has started")
    Install(true)
    ns.Waypoints = nil
end
SetG("Questie", nil); SetG("QuestieLoader", nil)
queries = 0
eq(Texts(IS.Lines(201)), "Sold by Quartermaster and 1 more (The Circle, Honored)", "the catalog needs no Questie"); eq(queries, 0)
eq(Texts(IS.Lines(205)), "Install Questie to see where it comes from. [grey]")
SetG("UnitFactionGroup", function() return nil end)
eq(Texts(IS.Lines(201)), "Sold by Quartermaster (The Circle, Honored)", "only vendors of no side while the side is unknown")
ns.Data.RepRewards, ns.Data.RepRewardVendors, ns.Data.RepRewardSources = nil, nil, nil
eq(#IS.Catalog(200), 0, "no catalog, no lines")

eq(IS.PickDrop({ 1, 2 }, nil, function(id) return NPCS[id] end, function() end).npc, 2, "the Rep Finder's drop pick lives here")
for name, old in pairs(saved) do _G[name] = old[1] end
