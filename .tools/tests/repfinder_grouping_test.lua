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
eq(g.repeatableNow, 1, "a repeatable that can start now")
eq(L.Group({ R(9, "A", 1, { repeatable = true, canStart = false, inProgress = true }) }).repeatableNow, 0, "a repeatable in the log is not counted")
eq(L.Group({ R(9, "A", 1, { repeatable = true, canStart = false }) }).repeatableNow, 0, "a locked repeatable is not counted")
eq(L.FirstQuest(g), 1, "the first quest that can start, not the one in progress")
eq(L.FirstQuest(L.Group({ R(9, nil, nil, { canStart = false }) })), 9)
eq(L.FirstQuest(L.Group({})), nil)
local o = L.OrderFactions({ { key = "a", open = 0, available = 0 }, { key = "b", open = 3, available = 1 },
    { key = "c", open = 2, available = 2 }, { key = "d", open = 1, available = 0 } })
eq(o[1].key, "c"); eq(o[2].key, "b"); eq(o[3].key, "d"); eq(o[4].key, "a")
local allianceCount = 0
for _, f in ipairs(ns.Data.RepFactions) do if f.side == nil or f.side == "Alliance" then allianceCount = allianceCount + 1 end end
ok(allianceCount < #ns.Data.RepFactions, "the catalog has a Horde-only faction to leave out")
eq(#L.FactionsFor("Alliance"), allianceCount); eq(L.IsLive(ns.Data.RepFactions[8], 9100), false)
local wardens = L.FactionById(2641)
local missions = {}
for id = 81730, 81747 do missions[#missions + 1] = id end
for id = 81855, 81874 do if id ~= 81862 and id ~= 81869 then missions[#missions + 1] = id end end
for _, id in ipairs({ 81786, 81787, 81788, 81789, 81817, 81820, 81826, 81830, 81832, 81833, 81834, 81835, 81837, 81838, 81839, 81850, 81851, 81852 }) do missions[#missions + 1] = id end
eq(#missions, 54, "the 54 Emerald Wardens missions")
for _, id in ipairs(missions) do eq(L.IsLive(wardens, id), false, id .. " has no ForeverDB data") end
for _, id in ipairs({ 81729, 81790, 81862, 81869, 81875, 82068 }) do eq(L.IsLive(wardens, id), true, id .. " is not a mission") end
local og = L.Group({ R(20, "Other", 50), R(21, nil, nil) })
eq(#og.zones, 2, "a real zone named Other stays apart from the giver-less fallback")
eq(og.zones[1].name, "Other"); eq(og.zones[1].quests[1].id, 20); eq(og.zones[1].unknown, nil)
eq(og.zones[2].name, "Other"); eq(og.zones[2].quests[1].id, 21); eq(og.zones[2].unknown, true)

