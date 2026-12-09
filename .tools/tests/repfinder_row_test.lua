local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/State.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Features/RepFinder/Map.lua")
for _, f in ipairs({ "Style", "QuestRow", "StepRow" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { GetQuestDifficultyColor = rawget(_G, "GetQuestDifficultyColor") }
_G.GetQuestDifficultyColor = function(level) return level >= 58 and { r = 1, g = 0.5, b = 0.25 } or { r = 0.25, g = 0.75, b = 0.25 } end
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local SEP = " \194\183 "
local GREY = "|cff808080"

local calls = {}
local row = ns.RepFinder.UI.QuestRow(UIParent, { onSelect = function(r) calls.select = r.id end, onChain = function(r) calls.chain = r.id end })
eq(row.height, 36, "36 px quest rows"); eq(row.routeButton, nil, "no route button on the row")
local fm = { faction = { id = 576, name = "Timbermaw Hold" } }
local view = { selected = { [576] = 1 }, expanded = {} }

local plain = { id = 8, name = "Pouches", rep = 500, level = 58, canStart = true, giver = { name = "Ekkal" }, chain = {} }
row:Update(plain, fm, view)
eq(row.icon.file, "Interface\\GossipFrame\\AvailableQuestIcon"); eq(row.icon.width, 16, "quest icon at native 16")
eq(row.icon.points[1][4], 8); eq(row.icon.points[1][5], -10)
eq(row.title.text, "Pouches"); eq(row.title.textColor[1], 1); eq(row.title.textColor[2], 0.5, "title in the difficulty colour")
eq(anchor(row.title, "TOPLEFT")[4], 30); eq(anchor(row.title, "TOPLEFT")[5], -4); eq(anchor(row.title, "RIGHT"), nil, "the title is sized, not stretched")
eq(row.title.width, 35, "a short title keeps its own width")
eq(row.rep.text, "+500", "a plain quest shows its own rep"); eq(row.rep.textColor[2], 1); eq(row.rep.textColor[1], 0.1, "in green")
eq(row.rep.fontObject, nil); eq(row.rep.font[2], 12, "12 pt like the title"); eq(row.rep.justifyH, "RIGHT")
eq(anchor(row.repBox, "TOPRIGHT")[4], -10, "rep edge RIGHT -10"); eq(anchor(row.repBox, "TOPRIGHT")[5], -4, "on the title's top")
eq(anchor(row.rep, "RIGHT")[2], row.repBox); eq(anchor(row.rep, "RIGHT")[3], "RIGHT"); eq(anchor(row.rep, "RIGHT")[5], 0); eq(anchor(row.rep, "TOPRIGHT"), nil)
eq(row.repBox.height, 12, "the rep box is as high as its text, so its top stays on the title top")
eq(row.repSlot.shown, false, "the rep column is measured on a hidden string"); eq(row.repSlot.text, "+00,000"); eq(row.repSlot.font[2], 12, "in the rep's role")
eq(row.repBox.width, 35, "a fixed column as wide as +00,000")
eq(row.sub.text, "Level 58", "line 2 no longer carries the rep"); eq(anchor(row.sub, "TOPLEFT")[5], -20); eq(row.sub.textColor[2], 1, "line 2 white")
eq(row.subState.shown, false, "a plain quest has no state part")
eq(row.chainButton.shown, false, "no chain icon on a plain quest")
eq(row.loss.shown, false, "no losses, no icon")
eq(row.hl.file, nil, "no quest log highlight art: the shared wash in both looks"); eq(row.hl.blendMode, "BLEND")
eq(anchor(row.hl, "TOPLEFT")[5], 0); eq(anchor(row.hl, "BOTTOMRIGHT")[5], 0, "the wash runs the full row height, like every other row")
env.Fire(row, "OnClick"); eq(calls.select, 8)
env.Fire(row.repBox, "OnEnter"); eq(env.tooltip.shown, false, "a plain quest's rep has no tooltip"); eq(row.hl.shown, true, "hovering the rep lights the row")
env.Fire(row.repBox, "OnLeave"); eq(row.hl.shown, false)
calls.select = nil; env.Fire(row.repBox, "OnClick"); eq(calls.select, 8, "a click on the rep selects the row")

local long = { id = 8, name = string.rep("x", 80), rep = 500, level = 58, canStart = true, chain = {} }
row:Update(long, fm, view)
eq(row.title.width, 322 - 10 - 35 - 6 - 30, "a long title stops 6 px before the rep column")

local entry = { key = 1, head = 1, chain = { { id = 1, name = "Death to the Dragonmaw", state = "current", rep = 100 }, { id = 2, name = "Stopping the Cycle", state = "todo", rep = 150 } },
    also = {}, members = { [1] = true, [2] = true }, ownGates = 0, sharedWith = {} }
local open = { id = 1, name = "Death to the Dragonmaw", rep = 100, level = 58, canStart = true, giver = { name = "Ekkal" }, entry = entry, chain = entry.chain,
    chainRep = { remaining = 250, total = 350, done = 1, count = 3, unknown = 0 } }
row:Update(open, fm, view)
eq(row.title.text, "Death to the Dragonmaw", "an unnamed chain shows the quest name")
eq(row.rep.text, "+250", "one number: the chain still to earn"); eq(row.sub.text, "Level 58", "unnamed chain: line 2 as a plain quest")
eq(row.subState.shown, false)
eq(row.chainButton.shown, true); eq(row.chainButton.width, 16); eq(row.chainButton.icon.width, 16)
eq(anchor(row.chainButton, "TOPLEFT")[2], row.title, "the chain icon follows the title"); eq(anchor(row.chainButton, "TOPLEFT")[3], "TOPRIGHT"); eq(anchor(row.chainButton, "TOPLEFT")[4], 4)
eq(anchor(row.chainButton, "TOPLEFT")[5], 1, "row top 3: inside line 1, not below it"); eq(anchor(row.chainButton, "LEFT"), nil)
eq(row.title.width, 110, "title sized to its text")
env.Fire(row.repBox, "OnEnter")
eq(env.tooltip.lines[1].left, "Death to the Dragonmaw", "a data tooltip names its subject"); ok(env.tooltip.lines[1].r > env.tooltip.lines[1].b, "in gold")
eq(env.tooltip.lines[2].left, "Still to earn: +250"); eq(env.tooltip.lines[3].left, "Whole chain: +350"); eq(env.tooltip.lines[4].left, "1 of 3 quests completed")
eq(#env.tooltip.lines, 4, "no extra notes without unknown, gates or sharing")
env.Fire(row.repBox, "OnLeave"); eq(env.tooltip.shown, false)

open.chainName = "The Dragonmaw Threat"
row:Update(open, fm, view)
eq(row.title.text, "The Dragonmaw Threat", "a named chain shows its name")
eq(row.sub.text, GREY .. "Next:|r Death to the Dragonmaw", "line 2 names the next quest")
eq(row.subState.shown, true); eq(row.subState.text, SEP .. "Level 58"); eq(row.subState.textColor[2], 1)
eq(anchor(row.subState, "LEFT")[2], row.sub); eq(anchor(row.subState, "LEFT")[3], "RIGHT", "the state follows the quest name")
open.chainName = string.rep("y", 80)
row:Update(open, fm, view)
eq(row.title.width, 221, "a long chain name leaves room for the icon")
open.name = string.rep("z", 80)
row:Update(open, fm, view)
eq(row.sub.width, 282 - row.subState.width, "the quest name truncates first, the state never")
open.name, open.chainName = "Death to the Dragonmaw", "The Dragonmaw Threat"
row:Update({ id = 1, name = "Assault", rep = 0, level = 30, canStart = false, reason = "Complete Brutal Politics", entry = entry, chain = entry.chain,
    chainName = "The Kolkar Campaign", chainRep = { remaining = 0, total = 0, done = 0, count = 2, unknown = 0 } }, fm, view)
eq(row.subState.text, SEP .. "Complete Brutal Politics"); eq(row.subState.textColor[2], 0.1, "a blocked state in red")
eq(row.rep.text, "+0"); eq(row.rep.textColor[1], 0.5, "+0 in grey")
row:Update({ id = 1, name = "Assault", rep = 0, level = 30, inProgress = true, entry = entry, chain = entry.chain, chainName = "K",
    chainRep = { remaining = -50, total = -50, done = 0, count = 2, unknown = 0 } }, fm, view)
eq(row.subState.text, SEP .. "Level 30", "the icon says in progress, line 2 the level"); eq(row.rep.text, "-50"); eq(row.rep.textColor[1], 1); eq(row.rep.textColor[2], 0.1, "a net loss in red")

local ACC = { ns.UI.Accent() }
row.chainButton.mouseOver = true; env.Fire(row.chainButton, "OnEnter")
eq(env.tooltip.lines[1].left, "K", "the tooltip names the chain"); eq(env.tooltip.lines[2].left, "Click to show the quest chain")
ok(env.tooltip.lines[2].r < 0.9, "the action line in grey")
eq(row.hl.shown, true, "hovering the chain icon keeps the row lit")
eq(row.chainButton.icon.vertexColor[1], ACC[1]); eq(row.chainButton.icon.vertexColor[3], ACC[3], "hover tints the chain with the accent, like the other icon buttons")
row.chainButton.mouseOver = false; env.Fire(row.chainButton, "OnLeave"); eq(env.tooltip.shown, false)
eq(row.chainButton.icon.vertexColor[1], 1, "the tint goes on leave")
calls.select = nil
env.Fire(row.chainButton, "OnClick"); eq(calls.chain, 1); eq(calls.select, nil, "the icon does not select")
row:Update(open, fm, view)
local CHAIN = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\chain.png"
eq(row.chainButton.icon.file, CHAIN, "our own chain icon"); eq(row.chainButton.icon.atlas, nil)
eq(row.chainButton.icon.width, 16); eq(row.chainButton.icon.alpha, 0.6, "collapsed idle at 0.6"); eq(row.chainButton.icon.desaturated, true, "collapsed in grey")
view.expanded[1] = true; row:Update(open, fm, view); eq(row.chainButton.expanded, true); eq(row.chainButton.pressed, nil, "not the accent-pressed icon button state")
eq(row.chainButton.icon.vertexColor[1], 1, "an expanded chain is the untinted silver icon")
eq(row.chainButton.icon.file, CHAIN, "the same file when expanded"); eq(row.chainButton.icon.alpha, 1, "expanded at full alpha")
eq(row.chainButton.icon.desaturated, false, "expanded in full colour")
env.Fire(row.chainButton, "OnEnter"); eq(env.tooltip.lines[1].left, "The Dragonmaw Threat"); eq(env.tooltip.lines[2].left, "Click to hide the quest chain"); env.Fire(row.chainButton, "OnLeave")
view.expanded[1] = nil; view.selected[576] = 9; row:Update(open, fm, view); eq(row.chainButton.icon.alpha, 0.6)
env.Fire(row, "OnEnter"); eq(row.chainButton.icon.alpha, 1, "row hover brightens the icon"); eq(row.chainButton.icon.desaturated, true, "and stays grey")
env.Fire(row, "OnLeave"); eq(row.chainButton.icon.alpha, 0.6)
local skinMedia = ns.UI.SkinMedia
ns.UI.SkinMedia = function(rel) return "EUI\\" .. rel end
row:Update(open, fm, view); eq(row.chainButton.icon.file, CHAIN, "our own chain while skinned too")
eq(row.chainButton.icon.alpha, 0.6); eq(row.chainButton.icon.desaturated, true); eq(row.chainButton.icon.vertexColor[1], 1, "idle untinted")
view.expanded[1] = true; row:Update(open, fm, view)
eq(row.chainButton.icon.alpha, 1); eq(row.chainButton.icon.desaturated, false); eq(row.chainButton.icon.vertexColor[1], 1, "expanded in full colour, never tinted")
row.chainButton.mouseOver = true; env.Fire(row.chainButton, "OnEnter"); eq(row.chainButton.icon.vertexColor[3], ACC[3], "hover tints an expanded chain too")
row.chainButton.mouseOver = false; env.Fire(row.chainButton, "OnLeave"); eq(row.chainButton.icon.vertexColor[1], 1)
eq(row.chainButton.icon.width, 16)
ns.UI.SkinMedia = skinMedia
view.expanded[1] = nil

row:Update(plain, fm, view)
eq(row.chainButton.shown, false, "a recycled chain row hides the icon"); eq(row.subState.shown, false, "and the Next: state")
eq(row.sub.text, "Level 58", "and shows the plain line 2"); eq(row.rep.text, "+500"); eq(row.title.text, "Pouches")
env.Fire(row.repBox, "OnEnter"); eq(env.tooltip.shown, false, "and drops the chain sum tooltip"); env.Fire(row.repBox, "OnLeave")

view.selected[576] = 9; row:Update(plain, fm, view); eq(row.hl.shown, false, "an unselected row has no highlight")
env.Fire(row, "OnEnter"); eq(row.hl.shown, true); eq(row.hl.blendMode, "BLEND")
eq(row.hl.colorTexture[1], 1); eq(row.hl.colorTexture[4], ns.UI.HOVER_ALPHA, "hover is the white wash at the shared alpha"); env.Fire(row, "OnLeave"); eq(row.hl.shown, false)
view.selected[576] = 8; row:Update(plain, fm, view); eq(row.hl.shown, true); eq(row.hl.colorTexture[2], 0.5, "selected in the difficulty colour")
eq(row.hl.colorTexture[4], 0.15, "as a faint wash"); eq(row.hl.blendMode, "BLEND")

local blocked = { id = 3, name = "Gated", rep = 75, level = 50, canStart = false, reason = "Requires Friendly", chain = {} }
row:Update(blocked, fm, view)
eq(row.sub.text, "Requires Friendly"); eq(row.sub.textColor[1], 1); eq(row.sub.textColor[2], 0.1, "the reason in red")
eq(row.rep.text, "+75", "a blocked row keeps its rep")
eq(row.icon.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK", "a blocked quest shows the lock"); eq(row.icon.width, 16, "the lock shares the 16 px icon box")
env.atlases["questlog-questtypeicon-lock"] = {}
row:Update(blocked, fm, view); eq(row.icon.atlas, "questlog-questtypeicon-lock", "the quest log lock when the client has it"); eq(row.icon.width, 16)
calls.select = nil; env.Fire(row, "OnClick"); eq(calls.select, 3, "a blocked row still selects")
row:Update({ id = 4, name = "R", rep = 1500, repeatable = true, canStart = true, giver = {}, chain = {} }, fm, view)
eq(row.icon.file, "Interface\\GossipFrame\\AvailableQuestIcon", "a repeatable to pick up: the overview's blue !")
ok(row.icon.vertexColor[3] > row.icon.vertexColor[1], "tinted blue"); eq(row.sub.text, "", "no level part when unknown"); eq(row.rep.text, "+1,500")
eq(ns.RepFinder.UI.QuestIcon({ repeatable = true, inProgress = true, complete = true }), "questRepeatable", "the blue ? only when ready to turn in")
eq(ns.RepFinder.UI.QuestIcon({ repeatable = true, inProgress = true }), "questInProgress", "in the log, not complete")
eq(ns.RepFinder.UI.QuestIcon({ repeatable = true, canStart = true }), "questRepeatableNow")
eq(ns.RepFinder.UI.QuestIcon({ inProgress = true, complete = true }), "questActive")
eq(row.title.textColor[2], 0.82, "unknown level in gold")
row:Update({ id = 7, name = "Q", rep = 10, questLevel = 55, canStart = true, giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "Level 55"); eq(row.title.textColor[2], 0.75)
local QL = ns.RepFinder.UI.QuestLevel
eq(QL({ questLevel = 58, level = 55 }), 58, "the quest's own level first, as the game shows it")
eq(QL({ questLevel = 0, level = 55 }), 55, "a zero quest level falls back to the required level")
eq(QL({ questLevel = -1, level = 40 }), 40); eq(QL({ level = 40 }), 40); eq(QL({}), nil)
row:Update({ id = 8, name = "Q", rep = 10, questLevel = 58, level = 55, canStart = true, giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "Level 58"); eq(row.title.textColor[2], 0.5, "the row colours by the quest level")
row:Update({ id = 5, name = "S", rep = 20, inProgress = true, reason = "Requires Friendly", giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "", "in progress: no reason and no word"); eq(row.icon.file, "Interface\\GossipFrame\\ActiveQuestIcon")
eq(row.icon.desaturated, true, "a grey ? while objectives are open")
row:Update({ id = 5, name = "S", rep = 20, level = 40, inProgress = true, reason = "Requires Friendly", giver = {}, chain = {} }, fm, view)
eq(row.sub.text, "Level 40"); eq(row.sub.textColor[2], 1, "never the red reason")
row:Update({ id = 5, name = "S", rep = 20, inProgress = true, complete = true, giver = {}, chain = {} }, fm, view)
eq(row.icon.desaturated, false, "the gold ? when ready to turn in"); eq(row.icon.file, "Interface\\GossipFrame\\ActiveQuestIcon")
env.atlases["SideInProgressquesticon"] = {}
row:Update({ id = 5, name = "S", rep = 20, inProgress = true, giver = {}, chain = {} }, fm, view)
eq(row.icon.atlas, "SideInProgressquesticon"); eq(row.icon.width, 14); eq(row.icon.height, 16, "16x18 atlas at 16 high")
env.atlases["SideInProgressquesticon"] = nil
eq(row.rep.text, "+20")
local ITEM_ICON = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\quest-item.png"
row:Update({ id = 6, name = "T", rep = 20, startItem = { name = "Totem" }, awaitsItem = true, reason = "Starts from an item", chain = {} }, fm, view)
eq(row.icon.file, ITEM_ICON); eq(row.sub.text, "Starts from an item")
row:Update({ id = 7, name = "U", rep = 20, startItem = { name = "Totem" }, canStart = false, reason = "Requires level 30", chain = {} }, fm, view)
eq(row.icon.atlas, "questlog-questtypeicon-lock", "another unmet requirement: the lock wins over the item")
row:Update({ id = 8, name = "V", rep = 20, startItem = { name = "Totem" }, canStart = true, chain = {} }, fm, view)
eq(row.icon.file, ITEM_ICON, "a held item that can start keeps the item icon")
local realApply = ns.UI.Textures.Apply
ns.UI.Textures.Apply = function() return false end
row:Update({ id = 9, name = "W", rep = 20, startItem = { name = "Totem" }, canStart = true, chain = {} }, fm, view)
eq(row.icon.colorTexture[1], 1, "an icon that cannot draw falls back to the plain dot"); eq(row.icon.width, ns.UI.Textures.DOT)
ns.UI.Textures.Apply = realApply
row:SetRowWidth(300); eq(row.width, 300)
row:Update(long, fm, view); eq(row.title.width, 219, "the title follows a narrower row")
row:SetRowWidth(322)
env.tooltip.shown = false
row:Update({ id = 31, name = "Short", rep = 5, level = 40, canStart = true, chain = {} }, fm, view)
env.Fire(row, "OnEnter"); eq(env.tooltip.shown, false, "a row that fits has no tooltip"); env.Fire(row, "OnLeave")
local cutName = string.rep("Long name ", 8)
row:Update({ id = 32, name = cutName, rep = 5, level = 40, canStart = false, reason = string.rep("Requires a long blocking quest ", 3), chain = {} }, fm, view)
env.Fire(row, "OnEnter"); eq(env.tooltip.shown, true, "a cut row shows its full text on hover")
eq(env.tooltip.lines[1].left, cutName); eq(env.tooltip.lines[1].g, 0.82, "the name in gold")
ok(env.tooltip.lines[2].left:find(string.rep("Requires a long blocking quest ", 3), 1, true), "and line 2 in full")
ok(env.tooltip.lines[2].left:find("|cff", 1, true) == 1, "a blocking reason stays red"); env.Fire(row, "OnLeave"); eq(env.tooltip.shown, false)
row:Update({ id = 33, name = "Short", rep = 5, level = 40, canStart = false, reason = string.rep("Requires a long blocking quest ", 3), chain = {} }, fm, view)
env.Fire(row, "OnEnter"); eq(env.tooltip.shown, true, "a cut line 2 alone is enough"); env.Fire(row, "OnLeave")
local longReason = string.rep("Requires a long blocking quest ", 3)
row:Update({ id = 1, name = "Short", rep = 5, level = 40, canStart = false, reason = longReason, entry = entry, chain = entry.chain, chainName = "K",
    chainRep = { remaining = 5, total = 5, done = 0, count = 2, unknown = 0 } }, fm, view)
local room = row.width - 10 - 30
ok(row.subState.width <= room, "the state never runs past the row edge"); ok(ns.UI.IsCut(row.subState), "it is cut instead")
eq(ns.UI.IsCut(row.sub), false, "Next: keeps its short name")
env.Fire(row, "OnEnter"); eq(env.tooltip.shown, true, "so its tooltip shows")
local l2 = env.tooltip.lines[2].left
eq(l2:sub(1, #row.sub.text), row.sub.text, "Next: keeps the row's colours")
local redHex = ns.RepFinder.UI.Style.Hex(ns.RepFinder.UI.Style.Color("red"))
ok(l2:find(redHex, 1, true) ~= nil and l2:find(redHex, 1, true) > l2:find("Short", 1, true), "red only after the next quest's name")
env.Fire(row, "OnLeave")

local costly = { id = 7, name = "Costly", rep = 10, level = 55, canStart = true,
    losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 }, { id = 21, name = "Booty Bay", amount = 5 } }, chain = {} }
calls.select = nil
row:Update(costly, fm, view)
eq(row.loss.shown, true, "a quest with losses shows the icon")
eq(row.loss.icon.file, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", "the alert file without the atlas")
eq(row.loss.width, 14); eq(row.loss.height, 14)
eq(anchor(row.loss, "RIGHT")[2], row.repBox); eq(anchor(row.loss, "RIGHT")[3], "LEFT"); eq(anchor(row.loss, "RIGHT")[4], -3, "3 px left of the rep column")
eq(anchor(row.loss, "RIGHT")[5], 0, "centred on the rep line"); eq(anchor(row.loss, "TOPRIGHT"), nil)
local li = anchor(row.loss.icon, "CENTER"); eq(li[2], row.loss); eq(li[3], "CENTER"); eq(li[4], 0); eq(li[5], 0, "the alert file sits centred")
eq(row.loss.icon.width, 14); eq(row.loss.icon.height, 14)
for _, rep in ipairs({ 1725, 3750, 10725 }) do
    row:Update({ id = 7, name = "Costly", rep = rep, level = 55, canStart = true, losses = costly.losses, chain = {} }, fm, view)
    eq(row.repBox.width, 35, "every rep width keeps one column: " .. rep); eq(anchor(row.loss, "RIGHT")[4], -3)
end
row:Update(costly, fm, view)
eq(row.sub.text, "Level 55"); eq(row.sub.textColor[2], 1, "the sub line stays white")
eq(row.title.text, "Costly")
row:Update({ id = 7, name = string.rep("x", 80), rep = 10, level = 55, canStart = true, losses = costly.losses, chain = {} }, fm, view)
eq(row.title.width, 322 - 10 - 35 - 17 - 6 - 30, "the title stops before the loss icon")
row:Update(costly, fm, view)
env.Fire(row.loss, "OnEnter")
eq(env.tooltip.shown, true); eq(env.tooltip.owner, row.loss)
eq(env.tooltip.lines[1].left, "Lowers reputation")
eq(env.tooltip.lines[2].left, "Magram Clan Centaur -100"); eq(env.tooltip.lines[3].left, "Booty Bay -5")
eq(row.hl.shown, true, "hovering the icon keeps the row hover")
env.Fire(row.loss, "OnLeave"); eq(env.tooltip.shown, false); eq(row.hl.shown, false)
env.Fire(row.loss, "OnClick"); eq(calls.select, 7, "a click on the icon selects the row")
env.atlases["transmog-icon-warning-small"] = {}
row:Update(costly, fm, view); eq(row.loss.icon.atlas, "transmog-icon-warning-small", "the warning atlas when the client has it")
eq(row.loss.width, 14, "drawn below its native 21 px")
li = anchor(row.loss.icon, "CENTER"); eq(li[4], 0); ok(math.abs(li[5] + 0.98) < 1e-6, "the atlas glyph nudged down onto the line: " .. li[5])
row:Update(plain, fm, view)
eq(row.loss.shown, false, "a recycled row hides the icon")
row:Update({ id = 9, rep = 10, reason = "Requires Friendly", losses = costly.losses, chain = {} }, fm, view)
eq(row.loss.shown, true, "a blocked row shows losses"); eq(row.sub.text, "Requires Friendly")
row:Update({ id = 9, rep = 0, level = 30, canStart = true, losses = { { id = 576, name = "Timbermaw Hold", amount = 250 } }, chain = {} }, fm, view)
eq(row.rep.text, "-250", "an own net loss shows signed"); eq(row.rep.textColor[2], 0.1, "in red")

local lossEntry = { key = 1, head = 1, also = { { id = 4, name = "Branch", state = "todo", rep = 10, losses = { { id = 21, amount = 7 } } } },
    members = {}, ownGates = 1, sharedWith = { 50 },
    chain = { { id = 1, name = "A", state = "done", rep = 100, losses = { { id = 92, amount = 999 } } },
        { id = 2, name = "B", state = "current", rep = 100, losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 } } },
        { id = 3, name = "C", state = "todo", rep = -50 } } }
local lossFm = { faction = { id = 576, name = "Timbermaw Hold" }, recs = { [50] = { id = 50, name = "Other start", chainName = "Plea To The Alliance" } } }
row:Update({ id = 2, name = "B", rep = 100, level = 30, canStart = true, entry = lossEntry, chain = lossEntry.chain,
    chainRep = { remaining = 50, total = 150, done = 1, count = 3, unknown = 2 } }, lossFm, view)
eq(row.loss.shown, true, "a chain with a loss on a step not done shows the icon")
env.Fire(row.loss, "OnEnter")
eq(env.tooltip.lines[1].left, "Lowers reputation")
eq(env.tooltip.lines[2].left, "Magram Clan Centaur -100", "done steps' losses are left out")
eq(env.tooltip.lines[3].left, "Timbermaw Hold -50", "an own loss on a step")
eq(env.tooltip.lines[4].left, "Faction 21 -7", "branch steps count too"); eq(#env.tooltip.lines, 4)
env.Fire(row.loss, "OnLeave")
env.Fire(row.repBox, "OnEnter")
eq(env.tooltip.lines[1].left, "B", "an unnamed chain titled by its quest")
eq(env.tooltip.lines[2].left, "Still to earn: +50"); eq(env.tooltip.lines[3].left, "Whole chain: +150"); eq(env.tooltip.lines[4].left, "1 of 3 quests completed")
eq(env.tooltip.lines[5].left, "2 quests without reward data"); eq(env.tooltip.lines[6].left, "1 step has its own requirement")
eq(env.tooltip.lines[7].left, "Shared with the Plea To The Alliance chain")
env.Fire(row.repBox, "OnLeave")
lossEntry.ownGates, lossEntry.sharedWith, lossFm.recs[50].chainName = 2, { 50 }, nil
row:Update({ id = 2, name = "B", rep = 100, level = 30, canStart = true, entry = lossEntry, chain = lossEntry.chain,
    chainRep = { remaining = 50, total = 150, done = 1, count = 3, unknown = 1 } }, lossFm, view)
env.Fire(row.repBox, "OnEnter")
eq(env.tooltip.lines[5].left, "1 quest without reward data"); eq(env.tooltip.lines[6].left, "2 steps have their own requirement")
eq(env.tooltip.lines[7].left, "Shared with the Other start chain", "an unnamed chain is named by its quest")
env.Fire(row.repBox, "OnLeave")

eq(ns.RepFinder.UI.QuestSub(costly), "Level 55")
local _, reasonBlocked = ns.RepFinder.UI.QuestSub({ id = 9, rep = 10, reason = "Requires Friendly" })
eq(reasonBlocked, true, "a reason row is blocked")
local progressText, progressBlocked = ns.RepFinder.UI.QuestSub({ id = 9, rep = 10, inProgress = true })
eq(progressText, "", "no in-progress word"); ok(not progressBlocked, "an in-progress row is not blocked")
eq(ns.RepFinder.UI.LossLines(costly.losses)[2].left, "Magram Clan Centaur -100")
eq(ns.RepFinder.UI.LossLines({ { id = 21, amount = 1500 } })[2].left, "Faction 21 -1,500", "unnamed faction and thousands")
eq(ns.RepFinder.UI.LossLines({}), nil)
eq(ns.RepFinder.UI.RepText(0), "+0"); eq(ns.RepFinder.UI.RepText(1150), "+1,150"); eq(ns.RepFinder.UI.RepText(-50), "-50"); eq(ns.RepFinder.UI.RepText(nil), "?")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
register({ Button = function() end, Panel = function() end, GetAccentColor = function() return 0.2, 0.4, 0.8 end })
local qrow = ns.RepFinder.UI.QuestRow(UIParent, {})
qrow:Update({ id = 1, name = "Q", rep = 10, canStart = true, giver = {}, chain = {} }, { faction = { id = 1 } }, {})
env.Fire(qrow, "OnEnter")
eq(qrow.hl.shown, true); eq(qrow.hl.file, nil, "no quest log highlight art in EUI"); eq(qrow.hl.blendMode, "BLEND")
ok(math.abs(qrow.hl.colorTexture[1] - 1) < 1e-6, "a white wash"); ok(math.abs(qrow.hl.colorTexture[4] - ns.UI.HOVER_ALPHA) < 1e-6, "at the shared hover alpha")
env.Fire(qrow, "OnLeave")
_G.EllesmereUI = nil
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
