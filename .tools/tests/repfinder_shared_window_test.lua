local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local env, h, R, db = S.env, S.h, S.R, S.db
local GZ, BB, IF, SW = 9101, 9102, 9104, 9103

local list = ns.Data.RepFactions
list[#list + 1] = { id = GZ, name = "Gadgetzan", group = "classic", start = 3000, kin = "steamwheedle" }
list[#list + 1] = { id = BB, name = "Booty Bay", group = "classic", start = 3000, kin = "steamwheedle" }
list[#list + 1] = { id = SW, name = "Stormwind", group = "cities", start = 3000, kin = "alliance-cities" }
list[#list + 1] = { id = IF, name = "Ironforge", group = "cities", start = 3000, kin = "alliance-cities" }
db[400] = { name = "Gadget run", reputationReward = { { GZ, 250 }, { BB, 62 } } }
db[401] = { name = "Bay errand", reputationReward = { { BB, 75 } } }
db[402] = { name = "Timber and bay", reputationReward = { { BB, 50 }, { 576, 500 } } }
db[403] = { name = "Stormwind job", reputationReward = { { SW, 250 }, { IF, 62 } } }
for id in pairs({ [400] = 1, [401] = 1, [402] = 1, [403] = 1 }) do h.modules.QuestieDB.QuestPointers[id] = 1 end

S.spec.enable({})
R.Toggle(); h.Flush()
R.OpenFaction(BB); R.Render()
local win = R.window
local page = win.page
local fm = win.model.byId[BB]
eq(fm.recs[400].sharedFrom, GZ); eq(#fm.groups.shared, 1); eq(fm.total, 2); eq(fm.available, 2)
local header = page:Header("shared")
ok(header, "shared quests have their own header"); eq(header.collapsed, true, "collapsed by default")
eq(header.label.text, "Shared from other towns"); eq(page.order[#page.order], "group:shared", "at the very bottom of the list")
for _, row in ipairs(page.rows) do ok(row.rec.id ~= 400, "a collapsed shared group shows no row") end
eq(R.IsCollapsed("shared"), true)
env.Fire(header, "OnClick"); h.Flush()
eq(R.IsCollapsed("shared"), false, "the header opens and the choice is kept")
local sharedRow
for _, row in ipairs(page.rows) do if row.rec.id == 400 then sharedRow = row end end
ok(sharedRow, "the open group lists its quest")
for _, stop in ipairs((R.GiverStops(fm))) do
    for _, id in ipairs(stop.questIds) do ok(id ~= 400, "a shared quest is no mark or route target") end
end

local sum, distinct, seen = 0, 0, {}
for _, f in ipairs(win.model.factions) do
    sum = sum + (f.available or 0)
    for _, id in ipairs(f.groups.availableIds or {}) do
        if not seen[id] then seen[id], distinct = true, distinct + 1 end
    end
end
ok(sum > distinct, "a quest of several factions is listed by each")
eq(win.model.available, distinct, "the total counts each quest once")
eq(R.HubCount(), tostring(distinct))
eq(R.HubCell().value, distinct .. " quests")

R.OpenFaction(IF); R.Render()
fm = win.model.byId[IF]
eq(fm.total, 0); eq(fm.allDone, false); eq(#fm.groups.shared, 1)
eq(page.emptyState.shown, false, "the list stays for a faction with only shared quests")
eq(page.empty.shown, true); eq(page.empty.text, "Nothing to pick up now.")
eq(page:Header("shared").label.text, "Shared from other cities")
R.ShowOverview(); R.Render()
local tipLines
local showLines = ns.UI.ShowLinesTooltip
ns.UI.ShowLinesTooltip = function(_, lines) tipLines = lines end
for _, row in ipairs(win.overview.rows) do
    if row.fm and row.fm.faction.id == IF then env.Fire(row, "OnEnter"); env.Fire(row, "OnLeave") end
end
ns.UI.ShowLinesTooltip = showLines
local said = false
for _, l in ipairs(tipLines or {}) do said = said or l.left == "The quests left give more to other cities." end
ok(said, "the overview row says why nothing is left")
S.Restore()
