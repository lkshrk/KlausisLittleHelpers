local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local env, h, R, db, states = S.env, S.h, S.R, S.db, S.states

local PLACE = { name = "Barrow Deeps", zone = "Winterspring", mapID = 1452, x = 0.529, y = 0.404, entrance = "Barrow Deeps entrance", instanceID = 3052 }
ns.Data.RepQuestFixes = { [300] = { rep = { { 576, 1500 } }, quest = { name = "Owl Statuette", level = 60 }, startItem = 910, dropFrom = { place = PLACE } } }
db[210] = { name = "Gem Cutting", reputationReward = { { 576, 150 } }, requiredSkill = { 755, 1 } }
db[211] = { name = "Fine Herbs", reputationReward = { { 576, 75 } }, requiredSkill = { 182, 150 } }
states[210], states[211] = 29, 10
h.modules.QuestieDB.QuestPointers[210], h.modules.QuestieDB.QuestPointers[211] = 1, 1
h.modules.QuestieProfessions = {
    HasProfessionAndSkillLevel = function(_, req) return req[1] == 182, false end,
    GetProfessionName = function(_, id) return id == 755 and "Jewelcrafting" or id == 182 and "Herbalism" or nil end,
}
local held = {}
rawset(C_Item, "GetItemCount", function(id) return held[id] or 0 end)
rawset(C_Item, "GetItemNameByID", function(id) return id == 910 and "Owl Statuette" or id == 900 and "Pouch" or nil end)
local mapInfo = C_Map.GetMapInfo
rawset(C_Map, "GetMapInfo", function(id) return id == 1452 and { name = "Winterspring" } or mapInfo(id) end)

S.spec.enable({})
R.Toggle(); h.Flush()
R.OpenFaction(576); R.Render()
local win = R.window
local page = win.page
local fm = win.model.byId[576]
ok(fm and fm.recs[210] and fm.recs[300], "the faction lists the profession quest and the item quest")

eq(fm.recs[210].profession.missing, true); eq(fm.recs[211].profession.missing, nil)
eq(#fm.groups.professions, 1); eq(fm.groups.professions[1].name, "Jewelcrafting")
local counted = 0
for _ in pairs(fm.recs) do counted = counted + 1 end
eq(fm.open, counted - 1, "the quest behind a lacking profession is not open"); eq(page.count.text, fm.done .. "/" .. fm.total)
local header = page:Header("profession:Jewelcrafting")
ok(header, "a lacking profession has its own header"); eq(header.collapsed, true, "collapsed by default"); eq(header.label.text, "Jewelcrafting")
eq(page.order[#page.order], "group:profession:Jewelcrafting", "at the very bottom of the list")
for _, row in ipairs(page.rows) do ok(row.rec.id ~= 210, "a collapsed profession group shows no row") end
eq(R.IsCollapsed("profession:Jewelcrafting"), true); eq(R.IsCollapsed("zone:Felwood"), false); eq(R.IsCollapsed("later"), true); eq(R.IsCollapsed("completed"), false)
env.Fire(header, "OnClick"); h.Flush()
eq(R.IsCollapsed("profession:Jewelcrafting"), false, "the header opens and the choice is kept")
local jewelRow
for _, row in ipairs(page.rows) do if row.rec.id == 210 then jewelRow = row end end
ok(jewelRow, "the open group lists its quest"); eq(jewelRow.sub.text, "Requires Jewelcrafting")
eq(R.UI.QuestIcon(jewelRow.rec), "lockQuest", "a locked row like any other")
for _, stop in ipairs((R.GiverStops(fm))) do
    for _, id in ipairs(stop.questIds) do ok(id ~= 210, "a profession quest is no mark or route target") end
end
local renders, render = 0, R.Render
R.Render = function(...) renders = renders + 1; return render(...) end
env.FireEvent("SKILL_LINES_CHANGED"); env.FireEvent("SKILL_LINES_CHANGED")
env.RunTimers(2.4); eq(renders, 0, "a skill change waits for Questie to read the professions")
h.Flush(); eq(renders, 1, "then refreshes once")
R.Render = render
R.SelectQuest(576, 210); R.Redraw()
eq(page.detail.rec.id, 210); eq(page.detail:SectionText("Requirements"), "Requires Jewelcrafting")
eq(page.detail.reqLines[1].met, false, "an unmet line with the lock")
R.SelectQuest(576, 211); R.Redraw()
eq(page.detail:SectionText("Requirements"), "Requires Herbalism 150", "a low skill names the real need")
local inLater = false
for _, rec in ipairs(fm.groups.later) do inLater = inLater or rec.id == 211 end
ok(inLater, "a quest of a profession the player has stays with the locked quests")

local owl = fm.recs[300]
eq(owl.awaitsItem, true); eq(owl.canStart, false); eq(owl.dropFrom.place, "Barrow Deeps")
local point, title = R.MapTarget(owl)
eq(point.mapID, 1452); eq(point.x, 0.529); eq(point.y, 0.404); eq(title, "Owl Statuette via Barrow Deeps entrance")
ok(owl.dropTime and owl.dropTime < math.huge, "the entrance is timed like a drop NPC")
local marked = false
for _, target in ipairs((R.MarkTargets(fm))) do marked = marked or target.title == "Owl Statuette via Barrow Deeps entrance" end
ok(marked, "Mark all targets the entrance while the item is missing")
R.SelectQuest(576, 300); R.Redraw()
eq(page.detail:SectionText("Notes"), "Drops in Barrow Deeps"); eq(page.detail.mapButton:IsEnabled(), true)
eq(page.detail:SectionText("Start"), "Owl Statuette", "the item entry while it is not held")
local before = fm.available
local today = S.spec.hub.today()
for _, line in ipairs(today or {}) do ok(line.text ~= "Owl Statuette", "no Today line without the item") end

held[910] = 1
env.FireEvent("BAG_UPDATE_DELAYED"); h.Flush()
fm = win.model.byId[576]
owl = fm.recs[300]
eq(owl.canStart, true, "holding the item makes the quest one to pick up now"); eq(owl.awaitsItem, false); eq(owl.requirements[#owl.requirements].met, true)
eq(owl.requirements[#owl.requirements].text, "Have Owl Statuette"); eq(fm.available, before + 1, "a bag change refreshes the count")
eq(R.MapTarget(owl), nil, "no entrance pin once the item is held"); eq(R.UI.QuestIcon(owl), "questItem")
eq(page.detail.rec.id, 300); eq(page.detail:SectionText("Start"), "Use Owl Statuette from your bags.")
today = S.spec.hub.today()
eq(today[1].text, "Reputation quests", "the quests line stays first")
local line = today[#today]
eq(line.text, "Owl Statuette"); eq(line.detail, "Starts Owl Statuette (Timbermaw Hold)"); eq(line.section, "reputation"); eq(line.target.faction, 576)
eq(line.iconFile, 134344, "the item's icon"); eq(#today, 2, "one line per held start item")
local cleaned = ns.HubContract.Line(line)
eq(cleaned.text, "Owl Statuette"); eq(cleaned.target.faction, 576, "the line passes the hub contract")
states[300] = nil; h.log[300] = true
R.Render()
eq(#(S.spec.hub.today() or {}) <= 1, true, "no line once the quest is in the log")
h.log[300] = nil

ns.Data.RepRewards = ns.Data.RepRewards or {}
local savedRewards, savedSources = ns.Data.RepRewards[576], ns.Data.RepRewardSources
ns.Data.RepRewards[576] = { [5] = { 9100 } }
ns.Data.RepRewardSources = { [576] = { [9100] = { kind = "quest", quest = 210, name = "Gem Cutting" } } }
R.SelectQuest(576, 100); R.Render()
page:SetView("rewards")
local reward = page.rewards.rows[1]
eq(reward.cost.text, "Quest reward: Gem Cutting (Jewelcrafting)"); eq(reward.link.shown, true)
env.Fire(reward.link, "OnMouseUp", "LeftButton"); h.Flush()
eq(page.activeView, "quests", "the reward's quest opens the Quests view"); eq(page.rewards.shown, false)
eq(R.view.selected[576], 210); eq(page.detail.rec.id, 210, "with the quest selected")
ns.Data.RepRewards[576], ns.Data.RepRewardSources = savedRewards, savedSources

R.index[576] = { 210 }
R.OpenFaction(576); R.Render()
fm = win.model.byId[576]
eq(fm.total, 0); eq(fm.open, 0); eq(fm.allDone, false); eq(#fm.groups.professions, 1)
eq(page.emptyState.shown, false, "the list stays for a faction with only profession quests"); eq(page.left.shown, true)
eq(page.empty.shown, true); eq(page.empty.text, "Nothing to pick up now.", "the empty line does not claim completion")
eq(page.order[1], "empty"); eq(page.order[2], "group:profession:Jewelcrafting")
eq(R.UI.Style.EmptyText({ repeatable = {}, later = {}, professions = fm.groups.professions }, { total = 2 }), "All quests completed.", "true of the counted quests")
eq(R.UI.Style.EmptyText({ repeatable = {}, later = {} }), "All quests completed.")
R.ShowOverview(); R.Render()
local tipLines
local showLines = ns.UI.ShowLinesTooltip
ns.UI.ShowLinesTooltip = function(_, lines) tipLines = lines end
for _, row in ipairs(win.overview.rows) do
    if row.fm and row.fm.faction.id == 576 then env.Fire(row, "OnEnter"); env.Fire(row, "OnLeave") end
end
ns.UI.ShowLinesTooltip = showLines
local said = false
for _, l in ipairs(tipLines or {}) do said = said or l.left == "The quests left need a profession you do not have." end
ok(said, "the overview row says why nothing is left")
rawset(C_Map, "GetMapInfo", mapInfo)
S.Restore()
