local TT = dofile(".tools/tests/tomtom_stub.lua")
local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "IconButton", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/Vendors.lua"); addon("Features/RepFinder/RewardItems.lua"); addon("Features/RepFinder/MapMarks.lua"); setfenv(assert(loadfile(".tools/tests/repfinder_givers_load.lua")), getfenv(1))()
for _, f in ipairs({ "Style", "Crest", "TopFrame", "QuestRow", "StepRow", "QuestList", "ItemEntry", "DetailBody", "DetailMapButton", "DetailPage", "VendorLine", "RewardsPage", "PageActions", "WritLink", "FactionPage" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
local saved = { FACTION_BAR_COLORS = rawget(_G, "FACTION_BAR_COLORS"), TomTom = rawget(_G, "TomTom"), C_Map = rawget(_G, "C_Map") }
_G.C_Map = { GetMapInfo = function(m) return m and {} or nil end }
_G.TomTom = TT({ AddWaypoint = function() end })
_G.FACTION_BAR_COLORS = { [4] = { r = 0.9, g = 0.7, b = 0 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function Tip(f)
    env.Fire(f, "OnEnter")
    local t = {}
    for _, l in ipairs(env.tooltip.lines or {}) do t[#t + 1] = l.left end
    local first = env.tooltip.lines and env.tooltip.lines[1]
    if first then eq(first.g, 0.82, "the tooltip title is gold") end
    env.Fire(f, "OnLeave")
    return table.concat(t, "|")
end

local R, h = ns.RepFinder, {}
local collapsed = { repeatable = true, later = false }
ns.GetSettings = function() return { collapsed = collapsed } end
local looks, onLooks = {}, ns.UI.OnLooksChanged
ns.UI.OnLooksChanged = function(t) if type(t) == "function" then looks[#looks + 1] = t end return onLooks(t) end
local page = R.UI.FactionPage(UIParent, setmetatable({}, { __index = function(_, k) return function(...) h[k] = { ... } end end }))
local function Rec(id, extra) local r = { id = id, name = "Q" .. id, rep = 100, requirements = {}, items = {}, chain = {}, giver = { name = "G", zone = "Felwood", mapID = 1448, x = 0.1, y = 0.2 }, canStart = true }
    for k, v in pairs(extra or {}) do r[k] = v end return r end
local a, b, c, d = Rec(100), Rec(101, { giver = { name = "G", zone = "Azshara", mapID = 1447, x = 0.3, y = 0.4 } }), Rec(102, { repeatable = true }), Rec(103, { canStart = false, reason = "Requires Friendly" })
local fm = { faction = { id = 576, name = "Timbermaw Hold", home = "Timbermaw Hold, Felwood and Winterspring", icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear" },
    standing = { label = "Neutral", reaction = 4, cur = 1969, max = 3000 },
    next = { standing = "Friendly", items = { "Formula: Enchant 2H Weapon - Agility", "Pattern: Warbear Harness" } },
    recs = { [100] = a, [101] = b, [102] = c, [103] = d }, total = 37, done = 23, available = 2,
    groups = { zones = { { name = "Felwood", quests = { a } }, { name = "Azshara", quests = { b } } }, repeatable = { c }, later = { d } } }
local view = { selected = { [576] = 100 }, expanded = { [100] = true } }
a.chain = { { id = 99, name = "Q99", state = "done" }, { id = 100, name = "Q100", state = "current" } }
local prefetched, realPrefetch = {}, R.RewardItems.Prefetch
R.RewardItems.Prefetch = function(ids) prefetched[#prefetched + 1] = ids end
page:Update(fm, view)
eq(#prefetched, 1, "opening a faction loads its rewards in the background")
page:Update(fm, view)
eq(#prefetched, 1, "a redraw of the same faction does not queue them again")
R.RewardItems.Prefetch = realPrefetch
ok(page.questsButton and page.rewardsButton, "faction navigation includes view buttons")
eq(anchor(page.rewardsButton, "TOPRIGHT")[2], page, "rewards button anchors to the right of the page")
eq(anchor(page.rewardsButton, "TOPRIGHT")[4], -14, "rewards button aligns with the right gutter")
eq(anchor(page.rewardsButton, "TOPRIGHT")[5], -R.UI.Layout.NAV_TOP, "on the nav row's line, like Factions and the arrows")
eq(page.questsButton.width, 88); eq(page.rewardsButton.width, 88, "one width for both view buttons"); eq(page.writLink:GetWidth(), 88, "and the Plan writs button beside them")
eq(page.questsButton.height, 22); eq(page.rewardsButton.height, 22)
eq(anchor(page.questsButton, "RIGHT")[2], page.rewardsButton, "quests button sits left of rewards")
for _, btn in ipairs({ page.questsButton, page.rewardsButton, page.markAll, page.home }) do
    eq(btn.template, "UIMenuButtonStretchTemplate", "one button template across the nav and toolbar")
end
env.Fire(page.rewardsButton, "OnClick")
eq(page.left.shown, false, "quest controls hidden in rewards view")
eq(page.detail.shown, false, "quest detail hidden in rewards view")
eq(page.rewards.shown, true, "rewards shown")
env.Fire(page.questsButton, "OnClick")
eq(page.left.shown, true, "quest controls restored")
eq(table.concat(page:ListOrder(), ","), "zone:Felwood,row:100,step:100:99,step:100:100,zone:Azshara,row:101,group:repeatable,group:later,row:103")
a.entry = { key = 99, head = 99, chain = a.chain, also = { { id = 104, name = "Q104", state = "todo", rep = 25 } }, members = {}, ownGates = 0, sharedWith = {} }
view.expanded[100] = nil
page:Update(fm, view)
eq(#page.steps, 0, "an entry's steps stay hidden until its key is expanded"); eq(#page.alsoLabels, 0)
view.expanded[99] = true
page:Update(fm, view)
eq(table.concat(page:ListOrder(), ",", 1, 6), "zone:Felwood,row:100,step:100:99,step:100:100,also:100,step:100:104", "branch steps follow under Also unlocks")
local alsoLabel = page.alsoLabels[1]
eq(alsoLabel.label.text, "Also unlocks"); eq(anchor(alsoLabel, "TOPLEFT")[4], 30); eq(alsoLabel.height, 18)
eq(-anchor(alsoLabel, "TOPLEFT")[5], 26 + 4 + 36 + 18 + 18, "the label right under the chain")
eq(page.steps[3].title.text, "Q104"); eq(page.steps[3].num.text, "", "branch steps are not numbered")
a.entry = nil; view.expanded[99], view.expanded[100] = nil, true
page:Update(fm, view)
eq(#page.alsoLabels, 0, "a recycled list drops the label")
ns.UI.OnLooksChanged = onLooks
local first = page.rows[1]
eq(first.rec, a); local before = first.title.width
first.title.GetUnboundedStringWidth = function() return 999 end
for _, fn in ipairs(looks) do fn() end
ok(before < 999 and first.title.width > before, "a looks change measures the shown rows again")
eq(page.rows[1].rec, a, "and keeps the list")
first.title.GetUnboundedStringWidth = nil
local buildList, rebuilds = page.BuildList, 0
page.BuildList = function(...) rebuilds = rebuilds + 1; return buildList(...) end
page.list:SetContentHeight(2000); page.list:SetScroll(150)
for _, fn in ipairs(looks) do fn() end
eq(rebuilds, 1, "a looks change rebuilds the shown list"); eq(page.list:GetScroll(), 150, "and keeps its scroll")
page:Hide()
for _, fn in ipairs(looks) do fn() end
eq(rebuilds, 1, "a hidden faction page is not rebuilt")
page:Show()
page.BuildList = buildList
eq(page.nextLabel, nil, "no Next label")
eq(page.nextText.shown, false, "listed items are not summarized below the standing bar")
eq(page.nextHit.shown, false, "listed items have no header tooltip")
local withNote = setmetatable({ faction = setmetatable({ note = "A faction note" }, { __index = fm.faction }) }, { __index = fm })
page:Update(withNote, view)
eq(page.nextText.text, "A faction note", "the faction note remains visible alongside listed items")
GameTooltip:Hide(); env.Fire(page.nextHit, "OnEnter"); eq(GameTooltip:IsShown(), false, "a note that fits needs no tooltip"); env.Fire(page.nextHit, "OnLeave")
page.nextText:SetWidth(20)
env.Fire(page.nextHit, "OnEnter"); eq(env.tooltip.text, "A faction note", "a cut note shows in full on hover"); env.Fire(page.nextHit, "OnLeave")
page.nextText:SetWidth(0)
page:Update(fm, view)
eq(page.markAll:IsEnabled(), true); eq(page.detail.title.text, "Q100")
env.Fire(page.prev, "OnClick"); eq(h.onStep[1], -1); env.Fire(page.next, "OnClick"); eq(h.onStep[1], 1)
env.Fire(page.home, "OnClick"); ok(h.onHome)
env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll[1], fm)
page.list:SetContentHeight(2000); page.list:SetScroll(200); page:Update(fm, view); eq(page.list:GetScroll(), 200, "refresh keeps the scroll")

eq(page.prev.width, 22); eq(page.next.height, 22, "page arrows as high as the buttons"); eq(page.prev.normalTexture, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
eq(page.next.normalTexture, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
eq(Tip(page.prev), "Previous faction", "a gold verb title; the target name comes from stepName"); eq(h.stepName[1], -1)
eq(Tip(page.next), "Next faction"); eq(h.stepName[1], 1)
eq(page.home.text, "Factions", "mixed case, not FACTIONS"); eq(page.home.width, 86); eq(page.home.height, 22)
eq(anchor(page.nav, "TOPLEFT")[4], 14); eq(anchor(page.nav, "TOPLEFT")[5], -8)
eq(anchor(page.header, "TOPLEFT")[4], 14); eq(anchor(page.header, "TOPLEFT")[5], -38); eq(page.header.height, 64)
eq(page.tint, nil, "no header tint"); eq(page.name.text, "Timbermaw Hold"); eq(page.name.textColor[2], 0.82, "title in gold")
eq(anchor(page.name, "TOPLEFT")[4], 74); eq(anchor(page.name, "TOPLEFT")[5], -10); eq(anchor(page.standCol, "TOPRIGHT")[5], -8)
eq(anchor(page.star, "LEFT")[2], page.name); eq(anchor(page.star, "LEFT")[4], ns.UI.Layout.ROW_GAP)
eq(page.name:GetWidth(), ns.UI.TextWidth(page.name), "the star follows the actual name width")
env.tooltip.shown = false; env.Fire(page.factionNameHit, "OnEnter"); eq(env.tooltip.shown, false)
page.name:SetWidth(10); env.Fire(page.factionNameHit, "OnEnter"); eq(env.tooltip.text, "Timbermaw Hold")
env.Fire(page.factionNameHit, "OnLeave"); page.name:SetWidth(ns.UI.TextWidth(page.name))
eq(Tip(page.star), "Add to favourites|Timbermaw Hold")
env.Fire(page.star, "OnClick"); eq(h.onStar[1], 576)
eq(page.homeLine.text, "Timbermaw Hold, Felwood and Winterspring"); eq(page.homeLine.textColor[1], 1)
eq(page.crest.width, 60); eq(page.crest.icon.file, fm.faction.icon); eq(anchor(page.crest, "TOPLEFT")[5], -2)
eq(page.standing.text, "Neutral"); near(page.standing.textColor[1], 0.9, "standing in FACTION_BAR_COLORS")
eq(page.standingCount.text, "1,969 / 3,000")
eq(page.bar.kind, "StatusBar"); eq(page.barHolder.width, 335); eq(page.barHolder.height, 18, "native bar size")
near(page.bar.value, 1969 / 3000, "bar value"); near(page.bar.barColor[1], 0.9, "bar in the standing colour")
eq(page.bar.barTexture, "Interface\\TargetingFrame\\UI-StatusBar", "a plain bar texture without the Journeys atlas")
eq(page.barBg.shown, true); near(page.barBg.colorTexture[1], 0.9, "the track in the standing colour"); eq(page.barBg.colorTexture[4], 0.25, "a faint track")
eq(anchor(page.divider, "LEFT")[4], 14); eq(anchor(page.divider, "RIGHT")[4], -14); eq(anchor(page.divider, "LEFT")[5], -110, "centred in its 16 px slot")

eq(anchor(page.left, "TOPLEFT")[4], 14); eq(anchor(page.left, "TOPLEFT")[5], -122); eq(page.left.width, 330)
eq(page.heading, nil, "no Quests heading under the pressed Quests button")
eq(page.count.text, "23/37"); eq(page.count.font[2], 10, "the count in the small role"); eq(page.count.textColor[1], 1, "white")
eq(page.countIcon.width, 14); eq(page.countIcon.file, "Interface\\RaidFrame\\ReadyCheck-Ready", "the done check")
local ci = anchor(page.countIcon, "TOPLEFT"); eq(ci[2], page.left); eq(ci[4], 10); eq(ci[5], -4)
local cc = anchor(page.count, "LEFT"); eq(cc[2], page.countIcon); eq(cc[3], "RIGHT"); eq(cc[4], 3)
env.Fire(page.countHit, "OnEnter"); eq(env.tooltip.text, "23 of 37 quests completed"); env.Fire(page.countHit, "OnLeave")
eq(page.markAll.text, "", "no label, an icon and a count"); eq(page.markAll.width, 52); eq(page.markAll.height, 22); eq(anchor(page.markAll, "TOPRIGHT")[2], page.left)
eq(page.markAll.pin.width, 6, "a plain dot without the pin art"); local mp = anchor(page.markAll.pin, "LEFT"); eq(mp[2], page.markAll); local probe = UIParent:CreateFontString(nil, "OVERLAY"); probe:SetText("00"); local SLOT = ns.UI.TextWidth(probe)
eq(mp[4], (52 - (6 + 3 + SLOT)) / 2, "pin and a two-digit count slot centred together")
eq(page.markAll.count.width, nil, "the count keeps its own width, so no digit is cut"); eq(page.markAll.count.justifyH, "LEFT")
eq(page.markAll.measure.shown, false, "the slot is measured on a hidden string"); eq(page.markAll.measure.text, "00")
local slot = { page.markAll.pin.points[1][4] }
eq(page.markAll.count.text, "2"); eq(page.markAll.count.shown, true); eq(page.markAll.count.font[2], 10); eq(page.markAll.count.textColor[1], 1)
local mc = anchor(page.markAll.count, "LEFT"); eq(mc[2], page.markAll.pin); eq(mc[4], 3)
ok(not page.markAll.pressed)
ok(page.markAll.pin:GetParent() ~= page.markAll, "the pin lives on a child frame so EUI restrips keep it")
ok(page.markAll.count:GetParent() ~= page.markAll, "and the count too")
eq(page.markAll.pin.alpha, 1); eq(page.markAll.count.alpha, 1, "an active control is bright")
local realTargets = R.MarkTargets
local function Targets(n) R.MarkTargets = function() local t = {}; for i = 1, n do t[i] = { mapID = 1, x = i, y = i, title = "N" .. i } end; return t end end
local pinX = {}
for _, n in ipairs({ 1, 12, 123 }) do
    Targets(n); page:Update(fm, view)
    eq(page.markAll.count.text, tostring(n)); pinX[#pinX + 1] = anchor(page.markAll.pin, "LEFT")[4]
end
R.MarkTargets = realTargets; page:Update(fm, view)
eq(pinX[1], slot[1]); eq(pinX[2], slot[1], "the pin stays put from one digit to two"); eq(pinX[3], slot[1], "and to three")
Targets(123); page:Update(fm, view)
ok(not ns.UI.IsCut(page.markAll.count), "a three-digit count is not cut")
ok(pinX[3] + 6 + 3 + ns.UI.TextWidth(page.markAll.count) <= 52, "and still fits inside the button")
R.MarkTargets = realTargets; page:Update(fm, view)
local targets, scans = R.MarkTargets, 0
R.MarkTargets = function(f) scans = scans + 1; return targets(f) end
page:UpdateListHead(fm); eq(scans, 1, "one target scan per list head update"); R.MarkTargets = targets
eq(Tip(page.markAll), "Mark all on the map|2 NPCs to mark")
eq(anchor(page.list, "TOPLEFT")[5], -26, "the list starts 4 below the 22 px button")
local tomtom = _G.TomTom
local waypoints = {}
_G.TomTom = TT({ AddWaypoint = function() end, WaypointExists = function(_, m) return waypoints[m] == true end })
waypoints[1448] = true
page:Update(fm, view)
eq(page.markAll.count.text, "1", "the count is the NPCs still to mark"); eq(page.markAll:IsEnabled(), true)
eq(page.markAll.pin.points[1][4], slot[1], "the pin stays put when the count changes")
eq(Tip(page.markAll), "Mark all on the map|1 NPC to mark")
waypoints[1447] = true
page:Update(fm, view)
eq(page.markAll:IsEnabled(), false, "every NPC marked: inactive"); eq(page.markAll.count.text, "0"); eq(page.markAll.count.shown, true)
eq(page.markAll.faceFrame.alpha, 0.35); eq(page.markAll.pin:GetParent(), page.markAll.faceFrame); eq(page.markAll.count:GetParent(), page.markAll.faceFrame)
eq(Tip(page.markAll), "Mark all on the map|Every NPC is already marked.")
env.combat = true; eq(Tip(page.markAll), "Mark all on the map|Every NPC is already marked.", "no combat line on an inactive control"); env.combat = false
h.onMarkAll = nil; env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll, nil, "nothing to mark: a click does nothing")
ok(not page.markAll.pressed, "never pressed")
waypoints[1447] = nil
page:Update(fm, view)
eq(page.markAll:IsEnabled(), true, "a removed waypoint re-enables the button on the next draw"); eq(page.markAll.count.text, "1")
env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll[1], fm)
_G.TomTom = tomtom
page:Update(fm, view); ok(not page.markAll.pressed); eq(page.markAll.count.shown, true)
_G.TomTom = nil
page:Update(fm, view)
eq(page.markAll:IsEnabled(), false, "no TomTom, no marks")
eq(page.markAll.faceFrame.alpha, 0.35, "an inactive control dims its face like a disabled icon button")
eq(page.markAll.count.text, "2", "the count still says how many there are")
eq(Tip(page.markAll), "Mark all on the map|Install TomTom to mark many places.")
h.onMarkAll = nil; env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll, nil, "a click without TomTom does nothing")
do
    local savedC, savedPt, savedTr, savedGet = _G.C_Map, rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack"), ns.GetSettings
    _G.C_Map = { GetMapInfo = function(m) return m and {} or nil end, SetUserWaypoint = function() end, ClearUserWaypoint = function() end,
        CanSetUserWaypointOnMap = function() return true end }
    _G.UiMapPoint = { CreateFromCoordinates = function() return {} end }
    _G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
    local choice = { provider = "game" }
    ns.GetSettings = function() return choice end
    _G.TomTom = TT({ AddWaypoint = function() end })
    page:Update(fm, view)
    eq(page.markAll:IsEnabled(), false, "TomTom available but the game provider chosen: no marks")
    eq(Tip(page.markAll), "Mark all on the map|Game waypoint shows one waypoint at a time. Choose TomTom in the General settings.")
    h.onMarkAll = nil; env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll, nil, "and a click does nothing")
    ns.GetSettings, _G.C_Map, _G.UiMapPoint, _G.C_SuperTrack = savedGet, savedC, savedPt, savedTr
    _G.TomTom = nil
end
_G.TomTom = {}
page:Update(fm, view)
eq(page.markAll:IsEnabled(), false, "a TomTom without AddWaypoint cannot mark")
eq(Tip(page.markAll), "Mark all on the map|Update TomTom to 4.4.0 or newer.", "an unusable TomTom is not a missing one")
_G.TomTom = TT({ AddWaypoint = function() end })
local lost = { id = 901, name = "Lost", rep = 10, canStart = true, giver = { name = "Hermit" }, requirements = {}, items = {}, chain = {} }
local unlocated = { faction = fm.faction, standing = fm.standing, recs = { [901] = lost }, total = 1, done = 0, available = 1, open = 0,
    groups = { zones = { { name = "Nowhere", quests = { lost } } }, repeatable = {}, later = {} } }
page:Update(unlocated, { selected = {}, expanded = {} })
eq(page.markAll:IsEnabled(), false, "quests to pick up, but no giver has a map point")
eq(Tip(page.markAll), "Mark all on the map|No map location known.", "the pin's wording, not 'nothing to pick up'")
_G.TomTom = nil
page:Update(fm, view)
_G.TomTom = TT({ AddWaypoint = function() end })
env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll[1], fm, "TomTom loaded after drawing: the click follows it")
eq(Tip(page.markAll), "Mark all on the map|2 NPCs to mark", "the tooltip follows TomTom too")
env.combat = true
eq(Tip(page.markAll), "Mark all on the map|2 NPCs to mark|Runs after combat.", "in combat the tooltip says the marks wait")
env.combat = false
page:Update(fm, view)
eq(anchor(page.detail, "TOPLEFT")[4], 354); eq(anchor(page.detail, "TOPLEFT")[5], -122)
eq(anchor(page.detail, "BOTTOMRIGHT")[4], -14); eq(anchor(page.detail, "BOTTOMRIGHT")[5], 10)

local rows, steps = page.rows, page.steps
eq(#rows, 3); eq(rows[1].rec, a); eq(rows[3].rec, d)
local function y(frame) return -anchor(frame, "TOPLEFT")[5] end
local felwood = page:Header("zone:Felwood")
eq(felwood.label.text, "Felwood"); eq(y(felwood), 0); eq(felwood.height, 26)
eq(y(rows[1]), 26 + 4, "row ROW_GAP below the zone header")
eq(#steps, 2); eq(anchor(steps[1], "TOPLEFT")[4], 30, "steps hang from the title column"); eq(steps[1].height, 18)
eq(y(steps[1]), y(rows[1]) + 36); eq(y(steps[2]), y(steps[1]) + 18)
eq(y(page:Header("zone:Azshara")), y(steps[2]) + 18 + 10, "GROUP_GAP before the next header")
eq(steps[1].num.text, "1."); eq(steps[1].title.text, "Q99"); eq(steps[2].title.text, "Q100"); eq(steps[1].markKind, "done")
h.onSelect, h.onSelectStep = nil, nil; env.Fire(steps[1], "OnClick"); eq(h.onSelectStep, nil, "a step outside the faction is not selectable")
env.Fire(steps[2], "OnClick"); eq(h.onSelectStep[1], a, "a faction step selects its quest as a step"); eq(h.onSelect, nil, "not as a row")
local rep, later = page:Header("repeatable"), page:Header("later")
eq(rep.label.text, "Repeatable"); eq(rep.count.text, "1"); eq(rep.collapsed, true)
eq(later.label.text, "Not available yet"); eq(later.collapsed, false)
eq(y(later), y(rep) + 26 + 10, "only GROUP_GAP after a collapsed header"); eq(y(rows[3]), y(later) + 26 + 4)
eq(page.list.contentHeight, y(rows[3]) + 36 + 4)
eq(page.left.shown, true, "a faction with quests shows the list"); eq(page.detail.shown, true, "and the detail pane"); eq(page.emptyState.shown, false, "and no empty state")
eq(rows[1].chainButton.expanded, true, "the expanded row's chain button knows it")
eq(rows[1].hl.shown, true, "the selected quest row is highlighted")

env.Fire(rep, "OnClick"); eq(h.onCollapse[1], "repeatable"); eq(h.onCollapse[2], false)
env.Fire(felwood, "OnClick"); eq(h.onCollapse[1], "zone:Felwood"); eq(h.onCollapse[2], true, "zones collapse too")
env.Fire(rows[2], "OnClick"); eq(h.onSelect[1], b)
env.Fire(rows[1].chainButton, "OnClick"); eq(h.onChain[1], a)
env.Fire(page.detail.mapButton, "OnClick"); eq(h.onMap[1], a)
eq(page.detail.routeButton, nil, "the detail page has no Route button")
eq(page.detail.chainToggle, nil, "the detail page has no chain button")


collapsed.repeatable, collapsed.later, collapsed["zone:Felwood"] = false, true, true
page:Update(fm, view)
eq(table.concat(page:ListOrder(), ","), "zone:Felwood,zone:Azshara,row:101,group:repeatable,row:102,group:later")
collapsed["zone:Felwood"] = nil
page:Update(fm, view)
eq(page.rows[3].rec, c); eq(page.rows[4], nil)

fm.recs[100] = nil
fm.groups.zones[1].quests = {}
table.remove(fm.groups.zones, 1)
page:Update(fm, view)
eq(page.detail.title.text, "Q101", "a vanished selection falls back to the first available quest")
eq(view.selected[576], 100, "the page does not write the view")
eq(page.rows[1].hl.shown, true, "the fallback quest row is highlighted")
fm.recs[100] = a

local kolkar = Rec(181, { rep = 0, outside = true })
fm.extra = { [181] = kolkar }
page:Update(fm, { selected = { [576] = 181 }, expanded = {} })
eq(page.detail.title.text, "Q181", "a selected outside chain step shows in the detail page")
eq(page.detail.rep.text, "+0")
fm.extra = nil

local ghost = Rec(500)
local stray = { faction = { id = 2, name = "G", home = "H", icon = "i" }, standing = { label = "Neutral", cur = 0, max = 3000 },
    recs = {}, total = 1, done = 0, available = 1, groups = { zones = { { name = "Nowhere", quests = { ghost } } }, repeatable = {}, later = {} } }
page:Update(stray, { selected = {}, expanded = {} })
eq(page.detail.shown, false, "a first quest missing from recs hides the detail pane"); eq(page.emptyState.shown, false, "the list still shows")
eq(page.rows[1].hl.shown, false, "and highlights no row")
local empty = { faction = { id = 1, name = "X", home = "Y", icon = "z" }, standing = { label = "Exalted", reaction = 8, cur = 999, max = 999, capped = true },
    recs = { [102] = c }, total = 1, done = 0, available = 0, groups = { zones = {}, repeatable = { c }, later = {} } }
page:Update(empty, { selected = {}, expanded = {} })
eq(table.concat(page:ListOrder(), ","), "empty,group:repeatable,row:102")
eq(page.empty.text, "Only repeatable quests to pick up now.", "a repeatable can be picked up")
eq(anchor(page.empty, "TOPLEFT")[4], 10, "the one-line empty at x 10"); ok(page.empty.textColor[1] < 1, "in grey"); eq(page.empty.font[2], 10, "small")
eq(page.left.shown, true); eq(page.detail.shown, true, "the repeatable fills the detail pane")
local locked = Rec(104, { repeatable = true, canStart = false })
page:Update({ faction = empty.faction, standing = empty.standing, recs = { [104] = locked }, total = 1, done = 0, available = 0, groups = { zones = {}, repeatable = { locked }, later = {} } }, { selected = {}, expanded = {} })
eq(page.empty.text, "Nothing to pick up now.", "no repeatable can start")
eq(page:Header("later"), nil, "an empty group shows no header"); eq(page.nextText.shown, false); eq(page.nextLabel, nil, "no Next label")
eq(page.standingCount.shown, false, "a capped standing shows no numbers"); near(page.bar.value, 1, "a capped bar is full")
local sd = { faction = { id = 809, name = "Shen'dralar", home = "The Athenaeum, Dire Maul", icon = "x", note = "Libram turn-ins give the Arcanum of Focus, Rapidity and Protection." },
    standing = { label = "Neutral", cur = 220, max = 3000 }, recs = {}, total = 9, done = 1, available = 0,
    groups = { zones = {}, repeatable = {}, later = {} } }
page:Update(fm, view); page.list:SetContentHeight(2000); page.list:SetScroll(300)
page:Update(sd, { selected = {}, expanded = {} })
eq(page.list:GetScroll(), 0, "another faction starts at the top"); eq(page.nextText.text, sd.faction.note)
eq(anchor(page.nextText, "TOPLEFT")[2], page.barHolder, "the note sits right under the bar")
eq(page.markAll:IsEnabled(), false); eq(#page:ListOrder(), 0, "nothing listed")
eq(page.left.shown, false, "a faction listing nothing hides the list"); eq(page.detail.shown, false, "and the detail pane")
local es = page.emptyState
eq(es.shown, true, "the shared empty state instead"); eq(anchor(es, "CENTER")[2], page.emptyArea, "centred in the content area")
eq(anchor(page.emptyArea, "TOPLEFT")[4], 14); eq(anchor(page.emptyArea, "TOPLEFT")[5], -122); eq(anchor(page.emptyArea, "BOTTOMRIGHT")[4], -14)
eq(es.heading.text, "All quests completed."); eq(es.icon.file, "x", "with the faction icon"); eq(es.line, nil, "a heading only")
page:SetView("rewards"); eq(es.shown, false, "the rewards view hides it"); page:SetView("quests"); eq(es.shown, true); eq(page.detail.shown, false)
h.onMarkAll = nil; env.Fire(page.markAll, "OnClick"); eq(h.onMarkAll, nil, "an inactive mark control does nothing")
eq(Tip(page.markAll), "Mark all on the map|No quests to pick up now."); eq(page.markAll.count.text, "0")
eq(page.upcoming.shown, false, "no upcoming line without an announcement"); eq(page.upcomingIcon.shown, false); eq(page.upcomingHit.shown, false)
sd.upcoming = "A future event will be available on December 9, 2026."
page:Update(sd, { selected = {}, expanded = {} })
eq(page.upcoming.text, sd.upcoming); eq(page.upcoming.shown, true, "the header names what is coming")
eq(page.upcoming.wordWrap, false); eq(page.upcoming.textColor[2], 1, "the announcement in small white"); eq(page.upcoming.font[2], 10)
eq(page.upcomingIcon.shown, true); eq(page.upcomingIcon.width, 12, "a 12 px clock before it")
eq(anchor(page.upcomingIcon, "TOPLEFT")[2], page.homeLine, "under the home line"); eq(anchor(page.upcoming, "LEFT")[2], page.upcomingIcon)
eq(page.upcomingIcon.colorTexture ~= nil, true, "a gold square without the clock atlas")
env.tooltip.shown = false; env.Fire(page.upcomingHit, "OnEnter"); eq(env.tooltip.shown, false, "no tooltip while the line fits")
page.upcoming.width = 40; env.Fire(page.upcomingHit, "OnEnter"); eq(env.tooltip.lines[1].left, sd.upcoming, "a cut line shows in full on hover"); env.Fire(page.upcomingHit, "OnLeave")
page.upcoming.width = nil
eq(es.heading.text, "All quests completed.", "the empty state keeps its own message; the header carries the upcoming line")
sd.upcoming = nil
local two = { faction = fm.faction, standing = fm.standing, recs = { [100] = Rec(100), [101] = Rec(101) }, total = 2, done = 0, available = 2,
    groups = { zones = { { name = "Felwood", quests = { Rec(100) } }, { name = "Azshara", quests = { Rec(101) } } }, repeatable = {}, later = {} } }
page:Update(two, { selected = {}, expanded = {} })
local function TopOf(f) return f.points[#f.points][5] end
eq(TopOf(page:Header("zone:Felwood")), 0, "the first header at the top")
eq(TopOf(page.rows[1]), -(26 + 4), "ROW_GAP after a header")
eq(TopOf(page:Header("zone:Azshara")), -(26 + 4 + 36 + 10), "GROUP_GAP before the next header")
eq(TopOf(page.rows[2]), -(26 + 4 + 36 + 10 + 26 + 4))
local held = Rec(104, { giver = false, startItem = { id = 5, name = "Tome" } })
local heldOnly = { faction = fm.faction, standing = fm.standing, recs = { [104] = held }, total = 1, done = 0, available = 1,
    groups = { zones = { { name = "Other", quests = { held } } }, repeatable = {}, later = {} } }
page:Update(heldOnly, { selected = {}, expanded = {} })
eq(page.markAll:IsEnabled(), false, "a held-item quest without a located drop leaves the mark control inactive")
local mixed = { faction = fm.faction, standing = fm.standing, recs = { [100] = a, [101] = b, [104] = held }, total = 3, done = 0, available = 3,
    groups = { zones = { { name = "Felwood", quests = { a } }, { name = "Other", quests = { held } } }, repeatable = {}, later = {} } }
page:Update(mixed, { selected = {}, expanded = {} })
eq(Tip(page.markAll), "Mark all on the map|1 NPC to mark", "the count leaves out the held-item quest"); eq(page.markAll.count.text, "1")
local nodata = { faction = fm.faction, standing = fm.standing, recs = {}, total = 0, done = 0, available = 0, questsUnavailable = "Quest data unavailable",
    groups = { zones = {}, repeatable = {}, later = {} } }
page:Update(nodata, { selected = {}, expanded = {} })
eq(page.count.text, ""); eq(page.countIcon.shown, false, "no done count without quest data"); eq(page.emptyState.heading.text, "Quest data unavailable")
env.tooltip.shown = false; env.Fire(page.countHit, "OnEnter"); eq(env.tooltip.shown, false, "and no count tooltip"); env.Fire(page.countHit, "OnLeave")
page:Update(mixed, { selected = {}, expanded = {} }); eq(page.countIcon.shown, true); eq(page.count.text, "0/3")

b.chain = { { id = 98, name = "Q98", state = "done" }, { id = 101, name = "Q101", state = "current" } }
view.expanded[101] = true
local function Widths(w, hgt)
    page.list:SetSize(w, hgt or 400); env.Fire(page.list, "OnSizeChanged", w, hgt or 400)
    local cw = page.list:ContentWidth()
    for _, r in ipairs(page.rows) do eq(r.width, cw, "rows follow the width") end
    for _, hd in ipairs(page.headers) do eq(hd.width, cw, "headers follow the width") end
    eq(page.steps[1].width, cw - 30, "steps follow the width")
end
page:Update(fm, view)
Widths(330); Widths(430)
Widths(330, 50); page.list:SetScroll(120); Widths(430, 50); eq(page.list:GetScroll(), 120, "a resize keeps the scroll")
view.expanded[101] = nil

env.atlases["ui-journeys-renown-progressbar-fill"] = {}; env.atlases["ui-journeys-renown-progressbar-bg"] = {}
env.atlases["ui-journeys-renown-progressbar-frame"] = {}; env.atlases["ui-journeys-renown-divider"] = {}
local art = R.UI.FactionPage(UIParent, {})
eq(art.bar.barTexture, "ui-journeys-renown-progressbar-fill", "the Journeys bar fill")
eq(art.barBg.atlas, "ui-journeys-renown-progressbar-bg"); eq(art.barFrame.atlas, "ui-journeys-renown-progressbar-frame")
eq(art.barFrame.shown, true); eq(art.divider.atlas, "ui-journeys-renown-divider"); eq(art.divider.height, 16)
art:Update(fm, view); eq(art.barBg.atlas, "ui-journeys-renown-progressbar-bg", "the Journeys track is kept"); eq(art.barBg.colorTexture, nil)

local writ = { faction = { id = 2586, name = "Azeroth Commerce Authority", home = "Redridge Mountains", icon = "Interface\\Icons\\INV_Crate_01", noQuests = true,
    note = "Reputation comes from Craftsman's Writs and Waylaid Crates." },
    standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 }, recs = {}, total = 0, done = 0, available = 0,
    groups = { zones = {}, repeatable = {}, later = {} } }
env.atlases["Waypoint-MapPin-Untracked"] = {}
local writPage = R.UI.FactionPage(UIParent, setmetatable({}, { __index = function() return function() end end }))
eq(writPage.markAll.pin.atlas, "Waypoint-MapPin-Untracked"); eq(writPage.markAll.pin.width, 14, "the pin at 14, under its native 30")
env.atlases["Waypoint-MapPin-Untracked"] = nil
writPage:Update(writ, { selected = {}, expanded = {} })
eq(writPage.nextText.text, writ.faction.note, "the writ faction page shows its note")
eq(#writPage.order, 0, "no rows"); eq(writPage.emptyState.heading.text, "No reputation quests in WoW Forever.")
writ.questsUnavailable = "Quest data unavailable"; writPage:Update(writ, { selected = {}, expanded = {} })
eq(writPage.emptyState.heading.text, "No reputation quests in WoW Forever.", "none before nodata, like the overview row")
writ.questsUnavailable = nil
eq(writPage.markAll:IsEnabled(), false, "no marking on an empty list")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local early = R.UI.FactionPage(UIParent, {}); early:Update(fm, view)
local sk = R.UI.FactionPage(UIParent, {})
local calls, fireLooks = {}, nil
register({ OnLooksChanged = function(fn) fireLooks = fn end, PageButton = function(f, dir) calls[f] = dir end, ApplyBarFill = function(f, flat) calls.fill = f; calls.flat = flat; f:SetStatusBarTexture("eui-fill"); f:SetStatusBarColor(0.5, 0.5, 0.5) end,
    Button = function(f) calls[f] = true end, Panel = function(f) calls.panels = (calls.panels or 0) + 1; calls[f] = "panel" end, Inset = function() end,
    Tab = function(f) calls.tabs = (calls.tabs or 0) + 1 end })
eq(calls[sk.barHolder], nil, "no panel border around the standing bar")
eq(calls.tabs, nil, "no EUI tab skin in the nav row"); eq(calls[sk.questsButton], true, "Quests is a skinned button"); eq(calls[sk.rewardsButton], true)
eq(calls[sk.prev], true, "prev takes the same button skin as Factions"); eq(calls[sk.next], true, "next takes the same button skin")
eq(calls[sk.home], true, "Factions takes the skin")
eq(sk.prev.arrow and sk.prev.arrow.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png", "prev shows the EUI arrow")
eq(sk.next.arrow and sk.next.arrow.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-right.png", "next shows the EUI arrow")
ok(sk.prev.arrow:GetParent() ~= sk.prev, "the arrow lives on a child frame so EUI restrips keep it")
sk.prev:Disable(); eq(sk.prev.arrow.alpha, 0.35, "a disabled arrow dims"); sk.prev:Enable(); eq(sk.prev.arrow.alpha, 1, "an enabled arrow is bright")
eq(calls.fill, sk.bar, "the bar takes EUI's fill"); eq(sk.barBg.shown, true, "EUI keeps a track"); eq(sk.barFrame.shown, false)
near(early.bar.barColor[1], 0.9, "a page drawn before EUI keeps the standing colour on its fill")
sk:Update(fm, view); near(sk.bar.barColor[1], 0.9, "the skinned fill in the standing colour, like the track and crest")
sk.bar:SetStatusBarColor(0.5, 0.5, 0.5); fireLooks(); near(sk.bar.barColor[1], 0.9, "a looks change repaints it")
eq(sk.bar.barTexture, "eui-fill", "the bar keeps the fill texture EUI set")
eq(calls.flat, true, "the standing bar asks EUI for its flat fill")
local zero = setmetatable({ standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 } }, { __index = fm })
sk:Update(zero, view); near(sk.bar.value, 0); eq(sk.barBg.shown, true, "an empty bar still shows its track")
near(sk.barBg.colorTexture[1], 0.9, "the EUI track in the standing colour"); eq(sk.barBg.colorTexture[4], 0.25)
_G.EllesmereUI = nil

do
    local sel = { selected = { [576] = 101 }, expanded = {} }
    page:Show(); page:Update(fm, sel)
    local measured = 0
    for _, row in ipairs(page.rows) do
        for _, fs in ipairs({ row.title, row.sub, row.subState, row.rep, row.repSlot }) do
            fs.GetUnboundedStringWidth = function(self) measured = measured + 1; return #(self.text or "") * 5 end
        end
    end
    page:Update(fm, sel)
    local perRow = measured / #page.rows
    ok(perRow <= 4, "a pooled row measures its text once per update (" .. perRow .. ")")
    local kept, builds, realBuild = page.rows, 0, page.BuildList
    page.BuildList = function(...) builds = builds + 1; return realBuild(...) end
    sel.selected[576] = 102
    page:Reselect(sel)
    eq(builds, 0, "a selection change repaints without rebuilding the list")
    eq(page.rows, kept, "and keeps the rows")
    local byId = {}
    for _, row in ipairs(page.rows) do byId[row.rec.id] = row end
    eq(byId[102].selected, true, "the clicked row is selected"); eq(byId[101].selected, false, "the old one is not")
    eq(byId[102].hl.shown, true, "and lit"); eq(byId[101].hl.shown, false)
    eq(page.detail.rec, c, "the detail shows the new quest")
    page.BuildList = realBuild
    for _, row in ipairs(page.rows) do
        for _, fs in ipairs({ row.title, row.sub, row.subState, row.rep, row.repSlot }) do fs.GetUnboundedStringWidth = nil end
    end
end
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
