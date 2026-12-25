local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "ScrollArea", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Core/Waypoints.lua"); addon("Features/RepFinder/Logic/Standing.lua")
for _, f in ipairs({ "Givers", "Map", "Professions", "RewardQuest", "State", "Vendors", "UI/Style", "UI/VendorLine", "UI/RewardsPage" }) do addon("Features/RepFinder/" .. f .. ".lua") end
local R, UI = ns.RepFinder, ns.UI
R.RewardItems = { Prefetch = function() end, Get = function(id) return "Reward " .. id, 123, 3 end, Retry = function() end, Failed = function() return false end }
local done = {}
_G.C_QuestLog = { IsQuestFlaggedCompleted = function(id) return done[id] == true end }
_G.C_Item = { GetItemCount = function() return 0 end }
_G.C_Map = { GetMapInfo = function(id) return { mapID = id } end }
local shown = {}
ns.Waypoints.Show = function(point, title, opts) shown[#shown + 1] = { point = point, title = title, key = opts.deferKey } end
local itemTip, lines
UI.ShowItemTooltip = function(_, id, text) itemTip = text end
UI.ShowLinesTooltip = function(_, l) lines = l end
UI.HideTooltip = function() itemTip, lines = nil, nil end

local jewel = { id = 20, name = "A Ring of Gems", state = "blocked", profession = { name = "Jewelcrafting", missing = true } }
local low = { id = 21, name = "Fine Work", state = "blocked", profession = { name = "Jewelcrafting", skill = 150 } }
local fm = { faction = { id = 1 }, standing = { reaction = 4 }, rewards = { [5] = { 10, 11, 12, 13, 14, 15, 16 } },
    recs = { [20] = jewel, [21] = low }, completed = { [22] = { id = 22, name = "Old Favour", state = "done" } } }
ns.Data = { RepRewardSources = { [1] = {
    [10] = { kind = "quest", quest = 20, name = "A Ring of Gems" },
    [11] = { kind = "quest", quest = 21, name = "Fine Work" },
    [12] = { kind = "quest", quest = 22, name = "Old Favour" },
    [13] = { kind = "quest", quest = 30, name = "Far Away" },
    [14] = { kind = "quest", quest = 31, name = "Nowhere and a very long quest name that does not fit" },
    [15] = { kind = "drop" },
    [16] = { kind = "quest", quest = 40, name = "Dust to Dust", profession = { id = 333, name = "Enchanting" },
        giver = { npc = 264797, name = "Aisarra Nightmeadow", mapID = 2482, x = 0.71, y = 0.512, zone = "Mount Hyjal" } },
} } }

eq(R.RewardQuest(fm, nil), nil); eq(R.RewardQuest(fm, { kind = "drop" }), nil, "only quest sources link")
local info = R.RewardQuest(fm, ns.Data.RepRewardSources[1][10])
eq(info.quest, 20); eq(info.rec, jewel); eq(info.done, false); eq(info.profession, "Jewelcrafting")
eq(R.RewardQuestText(info), "Quest reward: A Ring of Gems (Jewelcrafting)", "a lacking profession is named in brackets")
eq(R.RewardQuestAction(info), "quest", "a quest of the faction opens in the quest list")
info = R.RewardQuest(fm, ns.Data.RepRewardSources[1][11])
eq(info.profession, nil, "a profession the player has is not named"); eq(R.RewardQuestText(info), "Quest reward: Fine Work")
info = R.RewardQuest(fm, ns.Data.RepRewardSources[1][12])
eq(info.done, true, "a completed quest of the faction"); eq(R.RewardQuestAction(info), "quest")
eq(R.RewardQuestLines(info)[2].left, "Completed")
eq(R.RewardQuestAction(R.RewardQuest(fm, ns.Data.RepRewardSources[1][13])), nil, "no index, no map target for an outside quest")

R.index = {}
local giver = { name = "Jeweler", npcId = 7, mapID = 1448, x = 0.4, y = 0.5 }
R.Static = function(id) return id == 30 and { giver = giver } or nil end
R.modules = { QuestieDB = { QueryQuest = function(id) return id == 30 and { { 755, 1 } } or nil end },
    QuestieProfessions = { HasProfessionAndSkillLevel = function() return false, false end, GetProfessionName = function(_, id) return id == 755 and "Jewelcrafting" or nil end } }
addon("Features/RepFinder/Logic/PostRace.lua")
info = R.RewardQuest(fm, ns.Data.RepRewardSources[1][13])
eq(info.rec, nil); eq(info.point, giver, "an outside quest targets its giver"); eq(info.title, "Jeweler")
eq(info.profession, "Jewelcrafting", "an outside quest asks Questie for its profession")
eq(R.RewardQuestAction(info), "map")
local tip = R.RewardQuestLines(info)
eq(tip[1].left, "Far Away"); eq(tip[1].gold, true); eq(tip[2].left, "Requires Jewelcrafting"); eq(tip[2].grey, nil, "the state is a white line")
eq(tip[3].left, "Click to mark Jeweler on the map."); eq(tip[3].grey, true)
R.ShowRewardQuestOnMap(info)
eq(#shown, 1); eq(shown[1].point, giver); eq(shown[1].key, "KLH_RepFinderRewardQuest")
done[30] = true
info = R.RewardQuest(fm, ns.Data.RepRewardSources[1][13])
eq(info.done, true); eq(R.RewardQuestAction(info), nil, "a completed outside quest is not clickable"); eq(info.profession, nil)

local carried = ns.Data.RepRewardSources[1][16]
info = R.RewardQuest(fm, carried)
eq(info.rec, nil); eq(info.profession, "Enchanting", "a quest Questie lacks takes its profession from the source")
eq(R.RewardQuestText(info), "Quest reward: Dust to Dust (Enchanting)")
eq(info.giver.npcId, 264797); eq(info.point, info.giver, "and its giver"); eq(info.point.mapID, 2482); eq(info.point.x, 0.71)
eq(info.title, "Aisarra Nightmeadow"); eq(R.RewardQuestAction(info), "map")
eq(R.RewardQuestLines(info)[2].left, "Requires Enchanting"); eq(R.RewardQuestLines(info)[3].left, "Click to mark Aisarra Nightmeadow on the map.")
R.ShowRewardQuestOnMap(info)
eq(shown[#shown].point.npcId, 264797); eq(shown[#shown].title, "Aisarra Nightmeadow")
R.modules.QuestieProfessions.HasProfessionAndSkillLevel = function(_, need) return need[1] == 333, need[1] == 333 end
info = R.RewardQuest(fm, carried)
eq(info.profession, nil, "with the profession nothing is appended"); eq(R.RewardQuestText(info), "Quest reward: Dust to Dust")
eq(R.RewardQuestLines(info)[2].left, "Not completed"); eq(R.RewardQuestAction(info), "map")
R.modules.QuestieProfessions.GetProfessionName = nil
R.modules.QuestieProfessions.HasProfessionAndSkillLevel = function() return false, false end
eq(R.RewardQuest(fm, carried).profession, "Enchanting", "the source's name stands in for Questie's")
R.modules.QuestieProfessions = nil
info = R.RewardQuest(fm, carried)
eq(info.profession, nil, "unknown without Questie's profession module"); eq(R.RewardQuestAction(info), "map")
eq(R.RewardQuestAction(R.RewardQuest(fm, { kind = "quest", quest = 41, name = "No Giver", profession = carried.profession })), nil, "no giver, no click")
done[40] = true
info = R.RewardQuest(fm, carried)
eq(info.done, true); eq(info.profession, nil); eq(R.RewardQuestAction(info), nil)
done[40] = nil
R.modules.QuestieProfessions = { HasProfessionAndSkillLevel = function() return false, false end }
done[30] = nil

local function RowFor(page, id)
    for _, row in ipairs(page.rows) do
        if row.itemID == id then return row end
    end
end
local hits = {}
local page = R.UI.RewardsPage(UIParent, { onQuest = function(i, action) hits[#hits + 1] = { i.quest, action } end })
page:Update(fm)
local row = RowFor(page, 10)
eq(row.cost.text, "Quest reward: A Ring of Gems (Jewelcrafting)"); eq(row.cost.alpha, UI.IDLE_ALPHA, "a reward behind a lacking profession is dimmed")
eq(row.link.shown, true); eq(row.sourceDone.shown, false)
env.Fire(row.link, "OnEnter")
eq(row.wash.shown, true, "the row stays washed over its link"); eq(lines[1].left, "A Ring of Gems"); eq(lines[2].left, "Requires Jewelcrafting")
eq(lines[3].left, "Click to show the quest.")
env.Fire(row.link, "OnLeave"); eq(row.wash.shown, false)
env.Fire(row.link, "OnMouseUp", "RightButton"); eq(#hits, 0, "only a left click follows the link")
env.Fire(row.link, "OnMouseUp", "LeftButton"); eq(hits[1][1], 20); eq(hits[1][2], "quest")
env.Fire(row, "OnEnter"); eq(itemTip, "Quest reward: A Ring of Gems (Jewelcrafting)", "the item tooltip keeps the source text"); env.Fire(row, "OnLeave")
eq(RowFor(page, 11).cost.alpha, 1, "a quest the player can work toward is not dimmed")
local finished = RowFor(page, 12)
eq(finished.sourceDone.shown, true, "a completed quest shows the done check"); eq(finished.sourceDone.width, R.UI.Layout.SMALL_ICON)
eq(finished.title.points[2][2], finished.sourceDone, "the title ends before the done check")
local outside = RowFor(page, 13)
eq(outside.link.shown, true); env.Fire(outside.link, "OnMouseUp", "LeftButton"); eq(hits[2][1], 30); eq(hits[2][2], "map")
local carriedRow = RowFor(page, 16)
eq(carriedRow.cost.text, "Quest reward: Dust to Dust (Enchanting)"); eq(carriedRow.cost.alpha, UI.IDLE_ALPHA, "dimmed without the source's profession")
eq(carriedRow.link.shown, true); env.Fire(carriedRow.link, "OnMouseUp", "LeftButton"); eq(hits[3][1], 40); eq(hits[3][2], "map")
local nowhere = RowFor(page, 14)
eq(nowhere.link.shown, false, "no target, no link"); eq(nowhere.cost.width, 190, "a long source label is bounded")
eq(RowFor(page, 15).link.shown, false, "a world drop has no link"); eq(RowFor(page, 15).cost.alpha, 1)
ns.Data.RepRewardSources = nil
page:Update(fm)
eq(RowFor(page, 10).link.shown, false, "a reused row drops its link"); eq(RowFor(page, 10).cost.alpha, 1); eq(RowFor(page, 12).sourceDone.shown, false)

R.view.expanded[5] = true
R.SelectQuest(1, 20)
eq(R.view.selected[1], 20, "selecting a quest from a reward"); eq(next(R.view.expanded), nil, "closes the open chain")
env.Restore()
