local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local fx = assert(loadfile(".tools/tests/fixtures/repfinder_questie.lua"))()
local db = {
    [1396] = { name = "Encroaching Wildlife", reputationReward = { { 576, 100 } }, requiredLevel = 30, questLevel = 37 },
    [1421] = { name = "The Lost Caravan", reputationReward = { { 576, 100 } }, preQuestSingle = { 1396 }, requiredLevel = 30 },
    [1398] = { name = "Driftwood", reputationReward = { { 576, 100 } }, preQuestSingle = { 1421 }, requiredLevel = 30 },
    [94929] = { name = "Deliver the Second Shipment", reputationReward = { { 2826, 10 } }, preQuestSingle = { 1398 }, requiredLevel = 36 },
}
local states = { [1421] = 7, [1398] = 7, [94929] = 7 }
local h = fx.Install(db, states, env)
addon("Core/Reputation.lua"); addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
ns.IS_FOREVER = true
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua")
for _, f in ipairs({ "Data/Factions", "Data/QuestFixes", "Data/Hints", "Logic/Standing", "Logic/Requirements", "Logic/Chains",
    "Logic/Grouping", "Logic/PostRace", "Givers", "IndexCache", "Questie", "Professions", "ChainNames", "Currencies", "Model", "State", "Map", "RewardQuest", "RewardItems", "UI/Style", "UI/QuestRow", "Vendors", "MapMarks", "UI/Crest", "UI/TopFrame", "UI/StepRow", "UI/QuestList", "UI/ItemEntry", "UI/DetailBody", "UI/DetailMapButton", "UI/DetailPage", "UI/VendorLine", "UI/RewardsPage", "UI/PageActions", "UI/WritLink", "UI/FactionPage" }) do
    addon("Features/RepFinder/" .. f .. ".lua")
end
setfenv(assert(loadfile(".tools/tests/repfinder_givers_load.lua")), getfenv(1))()
local R = ns.RepFinder
ns.GetSettings = function() return {} end
ns.RoutePlanner = { Ready = function() return false end, TravelTimes = function(points) local t = {} for i in ipairs(points) do t[i] = 90 end return t end }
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
eq(fm.extra[1396], nil, "completed lead-ins stay out of active records")
ok(R.Rec(fm, 1396), "completed chain step has selectable details")
eq(R.Rec(fm, 1396).canStart, false, "completed chain step is not routable")
eq(#fm.completedRows, 0, "completed chain steps do not duplicate the active chain")
eq(fm.memberOf[94929], 1398, "with the first two done, Driftwood represents the chain"); eq(later.entry.key, 1396, "the key stays the chain head")
eq(fm.groups.zones[1].quests[1], later); eq(#fm.groups.later, 0); eq(fm.available, 1)
row:Update(later, fm, { selected = {}, expanded = {} })
eq(row.sub.text, "|cff808080Next:|r Driftwood"); eq(row.rep.text, "+10")

h.done[1398], h.done[94929] = true, true
fm = R.BuildModel().byId[2826]
eq(fm.open, 0, "fully completed faction has no open quests")
eq(fm.available, 0, "fully completed faction offers no route stops")
eq(#fm.completedRows, 1, "fully completed faction keeps its completed quest visible")
eq(fm.completedRows[1].id, 94929)
eq(R.Rec(fm, 94929).state, "done")
local finished = fm.completedRows[1]
row:Update(finished, fm, { selected = {}, expanded = {} })
local r, g, b = R.UI.Style.Color("green")
eq(row.sub.textColor[1], r); eq(row.sub.textColor[2], g); eq(row.sub.textColor[3], b)
ns.CharData = function() return {} end
R.OpenFaction(2826)
local model = { factions = { fm }, byId = { [2826] = fm } }
R.ToggleChain(2826, finished, fm)
R.Reconcile(model)
eq(R.view.expanded[R.ExpandKey(finished)], true, "completed chain stays expanded after redraw")
R.ToggleChain(2826, finished, fm)
R.Reconcile(model)
eq(next(R.view.expanded), nil, "completed chain collapses after redraw")
for _, step in ipairs(finished.chain) do
    eq(step.state, "done", "all finished steps show completion")
    ok(R.Rec(fm, step.id), "completed outside steps remain selectable")
end

local full = R.BuildModel()
local all = full.byId[576]
eq(#all.completedRows, 1, "three completed faction quests fold to one row")
eq(all.open, 0); eq(all.available, 0); eq(all.done, 3)
local whole = all.completedRows[1]
eq(#whole.entry.chain, 3); eq(all.memberOf[1421], whole.id)
eq(all.memberOf[1398], whole.id)
local page
page = R.UI.FactionPage(UIParent, {
    onChain = function(rec) R.ToggleChain(576, rec, all); R.Reconcile(full); page:Update(all, R.view) end,
    onSelectStep = function(rec) R.SelectStep(576, rec.id); R.Reconcile(full); page:Update(all, R.view) end,
})
R.OpenFaction(576)
R.Reconcile(full)
page:Update(all, { selected = {}, expanded = {} })
eq(page.detail.rec, whole, "completed-only page has an initial detail")
local check = ns.UI.Textures.Resolve("met")
eq(page.rows[1].icon.file, check.file, "completed row uses the shared done fallback without atlases")
eq(page.detail.stateIcon.file, check.file, "completed detail uses the shared done fallback without atlases")
env.Fire(page.rows[1].chainButton, "OnClick")
eq(#page.steps, 3)
for _, step in ipairs(page.steps) do ok(step.stepRec); eq(step.markKind, "done"); eq(step.inert, false) end
env.Fire(page.steps[2], "OnClick")
eq(page.detail.rec.id, 1421)
env.Fire(page.rows[1].chainButton, "OnClick")
eq(#page.steps, 0); eq(page.detail.rec, whole)

ns.AddonLoaded = addonLoaded
for k, v in pairs(saved) do _G[k] = v[1] end
h.Restore()
env.Restore()
