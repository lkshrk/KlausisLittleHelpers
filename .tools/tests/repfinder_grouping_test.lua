addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
local L = ns.RepFinderLogic
local function R(id, zone, time, extra)
    local r = { id = id, giver = zone and { zone = zone } or nil, time = time, canStart = true }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end
local g = L.Group({ R(1, "Azshara", 540), R(2, "Felwood", 120), R(3, "Felwood", 300), R(4, "Felwood", 60, { repeatable = true }),
    R(5, "Felwood", 10, { canStart = false }), R(6, "Azshara", 30, { canStart = false, inProgress = true }), R(7, nil, nil, { canStart = false }),
    R(8, nil, nil, { canStart = false, inProgress = true }) })
eq(#g.zones, 3); eq(g.zones[1].name, "Azshara", "Azshara holds the nearest quest (in progress at 30)")
eq(g.zones[1].quests[1].id, 6); eq(g.zones[2].quests[1].id, 2); eq(g.zones[2].quests[2].id, 3)
eq(g.zones[3].name, "Other", "an in-progress quest without a giver lands in Other, last"); eq(g.zones[3].quests[1].id, 8)
eq(#g.repeatable, 1); eq(g.repeatable[1].id, 4)
eq(#g.later, 2); eq(g.later[1].id, 5); eq(g.later[2].id, 7)
eq(g.available, 3, "one-time quests that can start now"); eq(g.open, 8)
eq(L.FirstQuest(g), 1, "the first quest that can start, not the one in progress")
eq(L.FirstQuest(L.Group({ R(9, nil, nil, { canStart = false }) })), 9)
eq(L.FirstQuest(L.Group({})), nil)
local o = L.OrderFactions({ { key = "a", open = 0, available = 0 }, { key = "b", open = 3, available = 1 },
    { key = "c", open = 2, available = 2 }, { key = "d", open = 1, available = 0 } })
eq(o[1].key, "c"); eq(o[2].key, "b"); eq(o[3].key, "d"); eq(o[4].key, "a")
eq(#L.FactionsFor("Alliance"), 7); eq(L.IsLive(ns.Data.RepFactions[8], 9100), false)
local og = L.Group({ R(20, "Other", 50), R(21, nil, nil) })
eq(#og.zones, 2, "a real zone named Other stays apart from the giver-less fallback")
eq(og.zones[1].name, "Other"); eq(og.zones[1].quests[1].id, 20); eq(og.zones[1].unknown, nil)
eq(og.zones[2].name, "Other"); eq(og.zones[2].quests[1].id, 21); eq(og.zones[2].unknown, true)

local function F(id, extra)
    local fm = { faction = { id = id }, available = 0 }
    for k, v in pairs(extra or {}) do fm[k] = v end
    return fm
end
local list = { F(1, { available = 2 }), F(2), F(3, { exalted = true, available = 4 }), F(4, { allDone = true }), F(5, { available = 1 }) }
local groups = L.OverviewGroups(list, false)
eq(#groups, 3, "three groups")
eq(groups[1].name, "Quests available"); eq(groups[2].name, "Nothing to pick up right now"); eq(groups[3].name, "Completed")
eq(#groups[1].factions, 2); eq(groups[1].factions[1].faction.id, 1); eq(groups[1].factions[2].faction.id, 5, "model order kept")
eq(#groups[2].factions, 2, "all quests done but not Exalted is nothing to pick up"); eq(groups[2].factions[2].faction.id, 4)
eq(groups[3].factions[1].faction.id, 3, "Exalted is completed even with quests left")
groups = L.OverviewGroups(list, true)
eq(#groups, 2, "Hide completed drops the Completed group"); eq(groups[2].key, "idle")
groups = L.OverviewGroups({ F(1) }, false)
eq(#groups, 1, "empty groups are left out"); eq(groups[1].key, "idle")
eq(#L.OverviewGroups(nil, false), 0)
