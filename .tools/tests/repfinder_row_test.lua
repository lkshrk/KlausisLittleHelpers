local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Route.lua")
for _, f in ipairs({ "Style", "QuestRow", "ZoneHeader" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { GetQuestDifficultyColor = rawget(_G, "GetQuestDifficultyColor") }
_G.GetQuestDifficultyColor = function(level) return level >= 58 and { r = 1, g = 0.5, b = 0.25 } or { r = 0.25, g = 0.75, b = 0.25 } end

local calls = {}
local row = ns.RepFinder.UI.QuestRow(UIParent, { onSelect = function(r) calls.select = r.id end, onChain = function(r) calls.chain = r.id end })
eq(row.height, 36, "36 px quest rows"); eq(row.routeButton, nil, "no route button on the row")
local fm = { faction = { id = 576 } }
local view = { selected = { [576] = 1 }, expanded = {} }
local open = { id = 1, name = "Pouches", rep = 500, level = 58, canStart = true, giver = { name = "Ekkal" },
    chain = { { id = 1, state = "current" }, { id = 2, state = "todo" } } }
row:Update(open, fm, view)
eq(row.icon.file, "Interface\\GossipFrame\\AvailableQuestIcon"); eq(row.icon.width, 16, "quest icon at native 16")
eq(row.icon.points[1][4], 8); eq(row.icon.points[1][5], -10)
eq(row.title.text, "Pouches"); eq(row.title.textColor[1], 1); eq(row.title.textColor[2], 0.5, "title in the difficulty colour")
eq(row.title.points[1][4], 30); eq(row.title.points[1][5], -4)
eq(row.sub.text, "Level 58 \194\183 +500"); eq(row.sub.points[1][5], -20); eq(row.sub.textColor[2], 1, "sub line white")
eq(row.hl.file, "Interface\\QuestFrame\\UI-QuestLogTitleHighlight"); eq(row.hl.blendMode, "ADD")
eq(row.hl.shown, true, "the selected row is highlighted"); eq(row.hl.alpha, 0.8); eq(row.hl.vertexColor[2], 0.5, "in the difficulty colour")
eq(row.chainButton.shown, true); eq(row.chainButton.glyph.text, "+"); eq(row.chainButton.width, 16)
env.Fire(row.chainButton, "OnClick"); eq(calls.chain, 1)
env.Fire(row, "OnClick"); eq(calls.select, 1)
view.expanded[1] = true; row:Update(open, fm, view); eq(row.chainButton.glyph.text, "-"); eq(row.chainButton.pressed, true)
view.selected[576] = 9; row:Update(open, fm, view); eq(row.hl.shown, false, "an unselected row has no highlight")
env.Fire(row, "OnEnter"); eq(row.hl.shown, true); eq(row.hl.alpha, 0.4, "hover at 0.4"); env.Fire(row, "OnLeave"); eq(row.hl.shown, false)
local blocked = { id = 3, name = "Gated", rep = 75, level = 50, canStart = false, reason = "Needs Friendly", chain = {} }
row:Update(blocked, fm, view)
eq(row.sub.text, "Needs Friendly"); eq(row.sub.textColor[1], 1); eq(row.sub.textColor[2], 0.1, "the reason in red")
eq(row.icon.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK", "a blocked quest shows the lock"); eq(row.icon.width, 18, "lock at its native 18")
env.atlases["questlog-questtypeicon-lock"] = {}
row:Update(blocked, fm, view); eq(row.icon.atlas, "questlog-questtypeicon-lock", "the quest log lock when the client has it")
eq(row.chainButton.shown, false)
calls.select = nil; env.Fire(row, "OnClick"); eq(calls.select, 3, "a blocked row still selects")
row:Update({ id = 4, name = "R", rep = 1500, repeatable = true, canStart = true, giver = {}, chain = {} }, fm, view)
eq(row.icon.file, "Interface\\GossipFrame\\DailyActiveQuestIcon"); eq(row.sub.text, "+1,500", "no level part when unknown")
eq(row.title.textColor[2], 0.82, "unknown level in gold")
row:Update({ id = 7, name = "Q", rep = 10, questLevel = 55, canStart = true, giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "Level 55 \194\183 +10"); eq(row.title.textColor[2], 0.75)
row:Update({ id = 5, name = "S", rep = 20, inProgress = true, reason = "Needs Friendly", giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "In progress \194\183 +20", "in progress wins over a reason"); eq(row.icon.file, "Interface\\GossipFrame\\ActiveQuestIcon")
row:Update({ id = 6, name = "T", rep = 20, startItem = { name = "Totem" }, reason = "Starts from an item", chain = {} }, fm, view)
eq(row.icon.file, "Interface\\AddOns\\Questie\\Icons\\available_mobdrop.png"); eq(row.sub.text, "Starts from an item")
row:SetRowWidth(300); eq(row.width, 300)

local picked
local step = ns.RepFinder.UI.StepRow(UIParent, { onSelect = function(r) picked = r.id end })
eq(step.height, 18, "18 px chain steps")
local stepFm = { faction = { id = 576 }, recs = { [7] = { id = 7, name = "S", rep = 50, level = 40, canStart = true } } }
step:Update({ id = 7, name = "S", state = "done" }, 1, stepFm, { selected = {} })
eq(step.title.text, "1. S"); eq(step.title.alpha, 0.72, "done steps at 0.72"); eq(step.check.shown, true); eq(step.arrow.shown, false)
eq(step.check.file, "Interface\\RaidFrame\\ReadyCheck-Ready", "the ready check without the compare atlas")
env.Fire(step, "OnClick"); eq(picked, 7, "a faction step selects its quest")
step:Update({ id = 8, name = "T", state = "todo" }, 3, stepFm, { selected = {} })
eq(step.check.shown, false); eq(step.arrow.shown, false)
picked = nil; env.Fire(step, "OnClick"); eq(picked, nil, "an outside step does nothing")
env.Fire(step, "OnEnter"); eq(step.hl.shown, false, "an inert step does not light up"); env.Fire(step, "OnLeave")
step:Update({ id = 7, name = "S", state = "current" }, 2, stepFm, { selected = { [576] = 7 } })
eq(step.title.alpha, 1, "the current step is white"); eq(step.arrow.shown, true); eq(step.arrow.text, ">")
eq(step.hl.shown, true, "the step of the selected quest is highlighted")
env.atlases["achievementcompare-GreenCheckmark"] = {}
local native = ns.RepFinder.UI.StepRow(UIParent, {})
eq(native.check.atlas, "achievementcompare-GreenCheckmark"); eq(native.check.width, 9); eq(native.check.height, 11, "check at its native 9x11")

local toggled
local zone = ns.RepFinder.UI.ZoneHeader(UIParent, function(key, on) toggled = { key, on } end)
eq(zone.height, 26); eq(zone.blizzard, false, "no 3-slice art without the atlases"); eq(zone.plain.shown, true)
zone:Set("zone:Felwood", "Felwood", nil, false)
eq(zone.label.text, "Felwood"); eq(zone.label.textColor[2], 0.82, "zone name in gold"); eq(zone.glyph.text, "-"); eq(zone.count.text, "")
env.Fire(zone, "OnClick"); eq(toggled[1], "zone:Felwood"); eq(toggled[2], true, "a click asks to collapse")
zone:Set("later", "Not available yet", 3, true); eq(zone.glyph.text, "+"); eq(zone.count.text, "3")
env.Fire(zone, "OnClick"); eq(toggled[2], false)
for _, a in ipairs({ "options_listexpand_left", "_options_listexpand_middle", "options_listexpand_right", "options_listexpand_right_expanded" }) do env.atlases[a] = {} end
local art = ns.RepFinder.UI.ZoneHeader(UIParent)
eq(art.blizzard, true); eq(art.left.width, 12); eq(art.right.width, 28); eq(art.left.atlas, "options_listexpand_left")
eq(art.middle.horizTile, true, "the middle slice tiles")
art:Set("zone:Azshara", "Azshara", nil, false); eq(art.right.atlas, "options_listexpand_right_expanded"); eq(art.glyph.shown, false)
art:Set("zone:Azshara", "Azshara", nil, true); eq(art.right.atlas, "options_listexpand_right")

for k, v in pairs(saved) do _G[k] = v end
env.Restore()
