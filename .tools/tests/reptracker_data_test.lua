addon("Features/RepFinder/Data/Factions.lua")
addon("Features/RepTracker/Data/TurnInCounts.lua")
local counts, skip = ns.Data.RepTurnInCounts, ns.Data.RepTurnInSkip
local doc = assert(io.open("docs/rep-tracker-turnins.md")):read("*a")
local objectives = assert(loadfile(".tools/tests/fixtures/reptracker_questie_objectives.lua"))()

local function inDoc(id)
    return doc:find("%f[%d]" .. id .. "%f[%D]") ~= nil
end

local function notLive(id, only)
    for _, faction in ipairs(ns.Data.RepFactions) do
        for _, range in ipairs(faction.notLive or {}) do
            if (only == nil or faction.id == only) and id >= range[1] and id <= range[2] then return faction.id end
        end
    end
end

-- Inside another faction's notLive range (Brood of Nozdormu 9250-9271), but a quest of this faction only.
local OWN_FACTION = { [9259] = 21, [9266] = 577, [9267] = 470, [9268] = 369 }
for id, faction in pairs(OWN_FACTION) do
    ok(notLive(id) ~= nil and notLive(id) ~= faction, id .. " sits in another faction's range (stale entry otherwise)")
    ok(counts[id] ~= nil, id .. " is a table quest")
end

local entries = 0
for questID, entry in pairs(counts) do
    entries = entries + 1
    ok(type(questID) == "number", "quest key " .. tostring(questID) .. " is a number")
    ok(inDoc(questID), "quest " .. tostring(questID) .. " is in the doc")
    ok(notLive(questID, OWN_FACTION[questID]) == nil, "quest " .. tostring(questID) .. " is live")
    local items = 0
    for key, value in pairs(entry) do
        if type(key) == "number" then
            items = items + 1
            ok(type(value) == "number" and value >= 1 and value % 1 == 0, "count of " .. questID .. "/" .. key .. " is >= 1")
            ok(inDoc(key), "item " .. key .. " is in the doc")
        else
            ok(key == "rep" or key == "items" or key == "extra", "known field " .. tostring(key))
        end
    end
    ok(items >= 1, "quest " .. questID .. " has an item")
    ok(entry.rep == nil or (type(entry.rep) == "number" and entry.rep > 0), "rep of " .. questID)
    ok(entry.items == nil or entry.items == true, "items flag of " .. questID)
    ok(not skip[questID], "quest " .. questID .. " is not skipped")
    local questie = objectives[questID]
    ok(questie ~= nil, "quest " .. questID .. " is in the Questie objectives fixture")
    if entry.items then
        eq(#(questie or {}), 0, "quest " .. questID .. " uses items = true only where Questie has no objectives")
    else
        local set = {}
        for _, itemID in ipairs(questie or {}) do set[itemID] = true end
        for key in pairs(entry) do
            if type(key) == "number" then ok(set[key], "item " .. key .. " is in Questie's objectives for " .. questID) end
        end
        for itemID in pairs(set) do ok(entry[itemID] ~= nil, "Questie item " .. itemID .. " of " .. questID .. " has a count") end
        for itemID, count in pairs(entry.extra or {}) do
            ok(type(itemID) == "number" and not set[itemID] and entry[itemID] == nil, "extra item " .. tostring(itemID) .. " of " .. questID .. " is one Questie lacks")
            ok(type(count) == "number" and count >= 1 and count % 1 == 0, "extra count of " .. questID .. "/" .. tostring(itemID) .. " is >= 1")
            ok(inDoc(itemID), "extra item " .. tostring(itemID) .. " is in the doc")
        end
    end
    ok(entry.extra == nil or (type(entry.extra) == "table" and next(entry.extra) ~= nil), "extra of " .. questID .. " is a non-empty table")
end
for questID in pairs(objectives) do ok(counts[questID] ~= nil, "fixture quest " .. questID .. " is in the table") end
ok(not inDoc(846), "a partial id does not match"); ok(inDoc(8466))
ok(entries > 0)
eq(counts[86747].items, true); eq(counts[86747][235256], 5)
eq(counts[93925].items, true); eq(counts[93925][263439], 8)
for _, id in ipairs({ 98888, 98890, 98892, 98894, 98896, 98898, 98900, 98902 }) do eq(counts[id].rep, 150); eq(counts[id][274895], 3) end
for _, id in ipairs({ 8385, 8388 }) do
    eq(counts[id][20558], 3); eq(counts[id][20559], 3); eq(counts[id][20560], 3); eq(counts[id].extra[274895], 3)
end
eq(counts[7907][19228], 1); eq(counts[7927][19277], 1); eq(counts[7928][19257], 1); eq(counts[7929][19267], 1)
eq(ns.Data.RepKillCaps[576], 21000)

local skipped = 0
for id, flag in pairs(skip) do
    skipped = skipped + 1
    eq(flag, true)
    local inSpec = (id >= 8496 and id <= 8541) or id == 8548 or (id >= 8572 and id <= 8574) or (id >= 8770 and id <= 8787)
        or (id >= 8804 and id <= 8810) or id == 8829 or id == 9338 or id == 5218 or id == 5221 or id == 5224 or id == 5227
    ok(inSpec, "skip " .. id .. " is a Silithus field quest or a Western Plaguelands cauldron")
end
ok(skipped > 0); ok(doc:find("Silithus", 1, true) ~= nil, "the doc gives the skip reason")
for _, id in ipairs({ 5218, 5221, 5224, 5227 }) do eq(rawget(skip, id), true, "cauldron " .. id .. " is listed") end
eq(skip[5222], true, "an id inside the cauldron range is skipped"); eq(skip[5217], nil); eq(skip[5228], nil, "the cauldron lead-in stays")
ok(doc:find("Western Plaguelands cauldrons", 1, true) ~= nil, "the doc gives the cauldron skip reason")
