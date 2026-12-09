local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [1396] = { name = "Encroaching Wildlife", reputationReward = { { 72, 100 } }, requiredLevel = 30, questLevel = 37 },
    [1421] = { name = "The Lost Caravan", reputationReward = { { 72, 100 } }, preQuestSingle = { 1396 }, requiredLevel = 30 },
    [1398] = { name = "Driftwood", reputationReward = { { 72, 100 } }, preQuestSingle = { 1421 }, requiredLevel = 30 },
    [94929] = { name = "Deliver the Second Shipment", reputationReward = { { 2826, 10 } }, preQuestSingle = { 1398 }, requiredLevel = 36 },
}
local states = { [1421] = 7, [1398] = 7, [94929] = 7 }
local h = fx.Install(db, states, env)
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
ns.IS_FOREVER = true
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua")
for _, f in ipairs({ "Data/Factions", "Data/QuestFixes", "Data/Hints", "Logic/Standing", "Logic/Requirements", "Logic/Chains",
    "Logic/Grouping", "Givers", "Questie", "ChainNames", "Currencies", "Model", "State", "Map", "UI/Style", "UI/QuestRow" }) do
    addon("Features/RepFinder/" .. f .. ".lua")
end
local R = ns.RepFinder
ns.GetSettings = function() return {} end
ns.RoutePlanner = { TravelTimes = function(points) local t = {} for i in ipairs(points) do t[i] = 90 end return t end }
local addonLoaded = ns.AddonLoaded
ns.AddonLoaded = function(name) return name == "BtWQuests" or addonLoaded(name) end
local saved = { BtWQuestsCharacters = { rawget(_G, "BtWQuestsCharacters") }, BtWQuestsDatabase = { rawget(_G, "BtWQuestsDatabase") } }
_G.BtWQuestsCharacters = { GetPlayer = function() return {} end }
_G.BtWQuestsDatabase = {
    GetQuestItem = function(_, id) return db[id] and { item = { type = "chain", id = 42 } } or nil end,
    GetChainName = function(_, id) return id == 42 and "The Second Shipment" or nil end,
}
R.Connect(_G.QuestieLoader)
R.StartIndex(function() end)
h.Flush()
R.Retime()

local fm = R.BuildModel().byId[2826]
ok(fm, "Brotherhood of the Horse is listed for the Alliance")
eq(fm.recs[94929].canStart, false); eq(fm.recs[94929].reason, "Complete Driftwood")
for _, id in ipairs({ 1396, 1421, 1398 }) do
    ok(fm.extra[id], "lead-in " .. id .. " gets an outside record"); eq(fm.extra[id].rep, 0)
end
local rep = fm.extra[1396]
eq(rep.canStart, true)
eq(fm.memberOf[94929], 1396, "the step that can start represents the chain"); eq(rep.entry.key, 1396)
local chain = {}
for i, step in ipairs(rep.entry.chain) do chain[i] = step.id end
eq(table.concat(chain, ","), "1396,1421,1398,94929")
eq(#fm.groups.later, 0, "not grouped as not available")
local zone = fm.groups.zones[1]
ok(zone, "grouped under its zone"); eq(zone.quests[1], rep); eq(#zone.quests, 1, "one entry, not a row per step")
eq(fm.available, 1, "counted as available"); eq(fm.open, 1)
eq(rep.chainRep.remaining, 10, "the chain still to earn is the last step's reputation")
eq(rep.chainName, "The Second Shipment")

local row = R.UI.QuestRow(UIParent, {})
row:Update(rep, fm, { selected = {}, expanded = {} })
eq(row.title.text, "The Second Shipment")
eq(row.sub.text, "|cff808080Next:|r Encroaching Wildlife", "line 2 names the step to pick up")
eq(row.rep.text, "+10", "the row shows the chain's remaining sum")

h.done[1396], h.done[1421], states[1398] = true, true, 0
fm = R.BuildModel().byId[2826]
local later = fm.extra[1398]
eq(fm.extra[1396], nil, "a completed lead-in gets no record")
eq(fm.memberOf[94929], 1398, "with the first two done, Driftwood represents the chain"); eq(later.entry.key, 1396, "the key stays the chain head")
eq(fm.groups.zones[1].quests[1], later); eq(#fm.groups.later, 0); eq(fm.available, 1)
row:Update(later, fm, { selected = {}, expanded = {} })
eq(row.sub.text, "|cff808080Next:|r Driftwood"); eq(row.rep.text, "+10")

ns.AddonLoaded = addonLoaded
for k, v in pairs(saved) do _G[k] = v[1] end
h.Restore()
env.Restore()
