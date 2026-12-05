local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Features/RepFinder/Route.lua")
for _, f in ipairs({ "Style", "Crest", "TopFrame", "ChainList", "QuestRow", "ZoneHeader", "QuestList", "DetailPage", "RewardsPage", "FactionPage" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
local saved = { FACTION_BAR_COLORS = rawget(_G, "FACTION_BAR_COLORS") }
_G.FACTION_BAR_COLORS = { [4] = { r = 0.9, g = 0.7, b = 0 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

local R, h = ns.RepFinder, {}
local collapsed = { repeatable = true, later = false }
ns.GetSettings = function() return { collapsed = collapsed } end
local page = R.UI.FactionPage(UIParent, setmetatable({}, { __index = function(_, k) return function(...) h[k] = { ... } end end }))
local function Rec(id, extra) local r = { id = id, name = "Q" .. id, rep = 100, requirements = {}, items = {}, chain = {}, giver = { name = "G", zone = "Felwood" }, canStart = true }
    for k, v in pairs(extra or {}) do r[k] = v end return r end
local a, b, c, d = Rec(100), Rec(101, { giver = { name = "G", zone = "Azshara" } }), Rec(102, { repeatable = true }), Rec(103, { canStart = false, reason = "Needs Friendly" })
local fm = { faction = { id = 576, name = "Timbermaw Hold", home = "Timbermaw Hold, Felwood and Winterspring", icon = "Interface\\Icons\\Ability_Hunter_Pet_Bear" },
    standing = { label = "Neutral", reaction = 4, cur = 1969, max = 3000 },
    next = { standing = "Friendly", items = { "Formula: Enchant 2H Weapon - Agility", "Pattern: Warbear Harness" } },
    recs = { [100] = a, [101] = b, [102] = c, [103] = d }, total = 37, done = 23, available = 2,
    groups = { zones = { { name = "Felwood", quests = { a } }, { name = "Azshara", quests = { b } } }, repeatable = { c }, later = { d } } }
local view = { selected = { [576] = 100 }, expanded = { [100] = true }, detailChain = {} }
a.chain = { { id = 99, name = "Q99", state = "done" }, { id = 100, name = "Q100", state = "current" } }
page:Update(fm, view)
ok(page.questsButton and page.rewardsButton, "faction navigation includes view buttons")
eq(anchor(page.rewardsButton, "TOPRIGHT")[2], page, "rewards button anchors to the right of the page")
eq(anchor(page.rewardsButton, "TOPRIGHT")[4], -14, "rewards button aligns with the right gutter")
eq(anchor(page.questsButton, "RIGHT")[2], page.rewardsButton, "quests button sits left of rewards")
env.Fire(page.rewardsButton, "OnClick")
eq(page.left.shown, false, "quest controls hidden in rewards view")
eq(page.detail.shown, false, "quest detail hidden in rewards view")
eq(page.rewards.shown, true, "rewards shown")
env.Fire(page.questsButton, "OnClick")
eq(page.left.shown, true, "quest controls restored")
eq(table.concat(page:ListOrder(), ","), "zone:Felwood,row:100,step:100:99,step:100:100,zone:Azshara,row:101,group:repeatable,group:later,row:103")
eq(page.nextLabel.shown, false, "listed items have no header label")
eq(page.nextText.shown, false, "listed items are not summarized below the standing bar")
eq(page.nextHit.shown, false, "listed items have no header tooltip")
local withNote = setmetatable({ faction = setmetatable({ note = "A faction note" }, { __index = fm.faction }) }, { __index = fm })
page:Update(withNote, view)
eq(page.nextText.text, "A faction note", "the faction note remains visible alongside listed items")
env.Fire(page.nextHit, "OnEnter"); eq(env.tooltip.text, "A faction note"); env.Fire(page.nextHit, "OnLeave")
page:Update(fm, view)
eq(page.routeAll:IsEnabled(), true); eq(page.detail.title.text, "Q100")
env.Fire(page.prev, "OnClick"); eq(h.onStep[1], -1); env.Fire(page.next, "OnClick"); eq(h.onStep[1], 1)
env.Fire(page.home, "OnClick"); ok(h.onHome)
env.Fire(page.routeAll, "OnClick"); eq(h.onRouteAll[1], fm)
page.list:SetContentHeight(2000); page.list:SetScroll(200); page:Update(fm, view); eq(page.list:GetScroll(), 200, "refresh keeps the scroll")

eq(page.prev.width, 26); eq(page.next.height, 26); eq(page.prev.normalTexture, "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up")
eq(page.next.normalTexture, "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
env.Fire(page.prev, "OnEnter"); eq(env.tooltip.text, "Previous faction"); env.Fire(page.prev, "OnLeave")
env.Fire(page.next, "OnEnter"); eq(env.tooltip.text, "Next faction"); env.Fire(page.next, "OnLeave")
eq(page.home.text, "Factions", "mixed case, not FACTIONS"); eq(page.home.width, 86); eq(page.home.height, 22)
eq(anchor(page.nav, "TOPLEFT")[4], 14); eq(anchor(page.nav, "TOPLEFT")[5], -8)
eq(anchor(page.header, "TOPLEFT")[4], 14); eq(anchor(page.header, "TOPLEFT")[5], -38); eq(page.header.height, 64)
eq(page.tint, nil, "no header tint"); eq(page.name.text, "Timbermaw Hold"); eq(page.name.textColor[2], 0.82, "title in gold")
eq(anchor(page.name, "TOPLEFT")[4], 74); eq(anchor(page.name, "TOPLEFT")[5], -10); eq(anchor(page.standCol, "TOPRIGHT")[5], -8)
eq(page.homeLine.text, "Timbermaw Hold, Felwood and Winterspring"); eq(page.homeLine.textColor[1], 1)
eq(page.crest.width, 60); eq(page.crest.icon.file, fm.faction.icon); eq(anchor(page.crest, "TOPLEFT")[5], -2)
eq(page.standing.text, "Neutral"); near(page.standing.textColor[1], 0.9, "standing in FACTION_BAR_COLORS")
eq(page.standingCount.text, "1,969 / 3,000")
eq(page.bar.kind, "StatusBar"); eq(page.barHolder.width, 335); eq(page.barHolder.height, 18, "native bar size")
near(page.bar.value, 1969 / 3000, "bar value"); near(page.bar.barColor[1], 0.9, "bar in the standing colour")
eq(page.bar.barTexture, "Interface\\TargetingFrame\\UI-StatusBar", "a plain bar texture without the Journeys atlas")
eq(page.barBg.shown, true); near(page.barBg.colorTexture[1], 0.9, "the track in the standing colour"); eq(page.barBg.colorTexture[4], 0.25, "a faint track")
eq(page.divider.width, 733); eq(anchor(page.divider, "TOPLEFT")[4], 33); eq(anchor(page.divider, "TOPLEFT")[5], -102)

eq(anchor(page.left, "TOPLEFT")[4], 14); eq(anchor(page.left, "TOPLEFT")[5], -122); eq(page.left.width, 330)
eq(page.heading.text, "Quests"); eq(page.count.text, "23 / 37 done")
eq(page.routeAll.text, "Route all"); eq(page.routeAll.width, 84)
env.Fire(page.routeAll, "OnEnter"); eq(env.tooltip.text, "Route to all 2 quests you can pick up"); env.Fire(page.routeAll, "OnLeave")
eq(anchor(page.list, "TOPLEFT")[5], -26, "the list starts 4 below the 22 px Route all")
eq(anchor(page.detail, "TOPLEFT")[4], 354); eq(anchor(page.detail, "TOPLEFT")[5], -122)
eq(anchor(page.detail, "BOTTOMRIGHT")[4], -14); eq(anchor(page.detail, "BOTTOMRIGHT")[5], 10)

local rows, steps = page.rows, page.steps
eq(#rows, 3); eq(rows[1].rec, a); eq(rows[3].rec, d)
local function y(frame) return -anchor(frame, "TOPLEFT")[5] end
local felwood = page:Header("zone:Felwood")
eq(felwood.label.text, "Felwood"); eq(y(felwood), 0); eq(felwood.height, 26)
eq(y(rows[1]), 26, "row right below the zone header")
eq(#steps, 2); eq(anchor(steps[1], "TOPLEFT")[4], 34, "steps indented 34"); eq(steps[1].height, 18)
eq(y(steps[1]), y(rows[1]) + 36); eq(y(steps[2]), y(steps[1]) + 18)
eq(y(page:Header("zone:Azshara")), y(steps[2]) + 18 + 4, "4 px before the next header")
eq(steps[1].title.text, "1. Q99"); eq(steps[2].title.text, "2. Q100"); eq(steps[1].check.shown, true)
h.onSelect = nil; env.Fire(steps[1], "OnClick"); eq(h.onSelect, nil, "a step outside the faction is not selectable")
env.Fire(steps[2], "OnClick"); eq(h.onSelect[1], a, "a faction step selects its quest")
local rep, later = page:Header("repeatable"), page:Header("later")
eq(rep.label.text, "Repeatable"); eq(rep.count.text, "1"); eq(rep.collapsed, true)
eq(later.label.text, "Not available yet"); eq(later.collapsed, false)
eq(y(later), y(rep) + 26 + 4); eq(y(rows[3]), y(later) + 26)
eq(page.list.contentHeight, y(rows[3]) + 36 + 4)
eq(rows[1].chainButton.pressed, true, "the expanded row's chain button is pressed")
eq(rows[1].hl.shown, true, "the selected quest row is highlighted")

env.Fire(rep, "OnClick"); eq(h.onCollapse[1], "repeatable"); eq(h.onCollapse[2], false)
env.Fire(felwood, "OnClick"); eq(h.onCollapse[1], "zone:Felwood"); eq(h.onCollapse[2], true, "zones collapse too")
env.Fire(rows[2], "OnClick"); eq(h.onSelect[1], b)
env.Fire(rows[1].chainButton, "OnClick"); eq(h.onChain[1], a)
env.Fire(page.detail.mapButton, "OnClick"); eq(h.onMap[1], a)
env.Fire(page.detail.routeButton, "OnClick"); eq(h.onRoute[1], a, "the detail Route routes the selected quest")
env.Fire(page.detail.chainToggle, "OnClick"); eq(h.onDetailChain[1], a)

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

local ghost = Rec(500)
local stray = { faction = { id = 2, name = "G", home = "H", icon = "i" }, standing = { label = "Neutral", cur = 0, max = 3000 },
    recs = {}, total = 1, done = 0, available = 1, groups = { zones = { { name = "Nowhere", quests = { ghost } } }, repeatable = {}, later = {} } }
page:Update(stray, { selected = {}, expanded = {}, detailChain = {} })
eq(page.detail.empty.shown, true, "a first quest missing from recs leaves the detail page empty")
eq(page.rows[1].hl.shown, false, "and highlights no row")
local empty = { faction = { id = 1, name = "X", home = "Y", icon = "z" }, standing = { label = "Exalted", reaction = 8, cur = 999, max = 999, capped = true },
    recs = { [102] = c }, total = 1, done = 0, available = 0, groups = { zones = {}, repeatable = { c }, later = {} } }
page:Update(empty, { selected = {}, expanded = {}, detailChain = {} })
eq(table.concat(page:ListOrder(), ","), "empty,group:repeatable,row:102")
eq(page.empty.text, "Only repeatable quests right now.", "a repeatable can be picked up")
local locked = Rec(104, { repeatable = true, canStart = false })
page:Update({ faction = empty.faction, standing = empty.standing, recs = { [104] = locked }, total = 1, done = 0, available = 0, groups = { zones = {}, repeatable = { locked }, later = {} } }, { selected = {}, expanded = {}, detailChain = {} })
eq(page.empty.text, "Nothing to pick up right now.", "no repeatable can start")
eq(page:Header("later"), nil, "an empty group shows no header"); eq(page.nextText.shown, false); eq(page.nextLabel.shown, false)
eq(page.standingCount.shown, false, "a capped standing shows no numbers"); near(page.bar.value, 1, "a capped bar is full")
local sd = { faction = { id = 809, name = "Shen'dralar", home = "The Athenaeum, Dire Maul", icon = "x", note = "Libram turn-ins give the Arcanum of Focus, Rapidity and Protection." },
    standing = { label = "Neutral", cur = 220, max = 3000 }, recs = {}, total = 9, done = 1, available = 0,
    groups = { zones = {}, repeatable = {}, later = {} } }
page:Update(fm, view); page.list:SetContentHeight(2000); page.list:SetScroll(300)
page:Update(sd, { selected = {}, expanded = {}, detailChain = {} })
eq(page.list:GetScroll(), 0, "another faction starts at the top"); eq(page.nextText.text, sd.faction.note); eq(page.nextLabel.shown, false)
eq(page.routeAll:IsEnabled(), false); eq(page:ListOrder()[1], "empty"); eq(page.detail.empty.text, "No quests left for this faction.")
eq(page.empty.text, "No quests left for this faction.")
h.onRouteAll = nil; env.Fire(page.routeAll, "OnClick"); eq(h.onRouteAll, nil, "an inactive route all does nothing")
env.Fire(page.routeAll, "OnEnter"); eq(env.tooltip.text, "Nothing to pick up right now"); env.Fire(page.routeAll, "OnLeave")
eq(page.upcoming.shown, false, "no upcoming line without an announcement")
local plainHeight = page.list.contentHeight
sd.upcoming = "A future event will be available on December 9, 2026."
page:Update(sd, { selected = {}, expanded = {}, detailChain = {} })
eq(page.upcoming.text, sd.upcoming); eq(page.upcoming.shown, true, "the header names what is coming")
eq(anchor(page.upcoming, "TOPLEFT")[2], page.homeLine, "under the home line"); eq(page.upcoming.wordWrap, false)
eq(page.empty.text, "No quests left for this faction.\n" .. sd.upcoming, "and the empty list says it too")
ok(page.list.contentHeight > plainHeight, "the longer empty text gets its height")
sd.upcoming = nil
local held = Rec(104, { giver = false, startItem = { id = 5, name = "Tome" } })
local heldOnly = { faction = fm.faction, standing = fm.standing, recs = { [104] = held }, total = 1, done = 0, available = 1,
    groups = { zones = { { name = "Other", quests = { held } } }, repeatable = {}, later = {} } }
page:Update(heldOnly, { selected = {}, expanded = {}, detailChain = {} })
eq(page.routeAll:IsEnabled(), false, "a held-item quest alone leaves route all inactive")
local mixed = { faction = fm.faction, standing = fm.standing, recs = { [100] = a, [101] = b, [104] = held }, total = 3, done = 0, available = 3,
    groups = { zones = { { name = "Felwood", quests = { a } }, { name = "Other", quests = { held } } }, repeatable = {}, later = {} } }
page:Update(mixed, { selected = {}, expanded = {}, detailChain = {} })
env.Fire(page.routeAll, "OnEnter"); eq(env.tooltip.text, "Route to the 1 quest you can pick up", "the count leaves out the held-item quest")
env.Fire(page.routeAll, "OnLeave")

b.chain = { { id = 98, name = "Q98", state = "done" }, { id = 101, name = "Q101", state = "current" } }
view.expanded[101] = true
local function Widths(w, hgt)
    page.list:SetSize(w, hgt or 400); env.Fire(page.list, "OnSizeChanged", w, hgt or 400)
    local cw = page.list:ContentWidth()
    for _, r in ipairs(page.rows) do eq(r.width, cw, "rows follow the width") end
    for _, hd in ipairs(page.headers) do eq(hd.width, cw, "headers follow the width") end
    eq(page.steps[1].width, cw - 34, "steps follow the width")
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

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local sk = R.UI.FactionPage(UIParent, {})
local calls = {}
register({ PageButton = function(f, dir) calls[f] = dir end, ApplyBarFill = function(f, flat) calls.fill = f; calls.flat = flat; f:SetStatusBarTexture("eui-fill"); f:SetStatusBarColor(0.5, 0.5, 0.5) end,
    Button = function(f) calls[f] = true end, Panel = function() end, Inset = function() end })
eq(calls[sk.prev], true, "prev takes the same button skin as Factions"); eq(calls[sk.next], true, "next takes the same button skin")
eq(calls[sk.home], true, "Factions takes the skin")
eq(sk.prev.arrow and sk.prev.arrow.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png", "prev shows the EUI arrow")
eq(sk.next.arrow and sk.next.arrow.file, "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-right.png", "next shows the EUI arrow")
ok(sk.prev.arrow:GetParent() ~= sk.prev, "the arrow lives on a child frame so EUI restrips keep it")
sk.prev:Disable(); ok(sk.prev.arrow.alpha < 0.5, "a disabled arrow dims"); sk.prev:Enable(); ok(sk.prev.arrow.alpha > 0.5, "an enabled arrow is bright")
eq(calls.fill, sk.bar, "the bar takes EUI's fill"); eq(sk.barBg.shown, true, "EUI keeps a track"); eq(sk.barFrame.shown, false)
sk:Update(fm, view); near(sk.bar.barColor[1], 0.5, "EUI keeps its own bar colour")
eq(sk.bar.barTexture, "eui-fill", "the bar keeps the fill texture EUI set")
eq(calls.flat, true, "the standing bar asks EUI for its flat fill")
local zero = setmetatable({ standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 } }, { __index = fm })
sk:Update(zero, view); near(sk.bar.value, 0); eq(sk.barBg.shown, true, "an empty bar still shows its track")
near(sk.barBg.colorTexture[1], 0.9, "the EUI track in the standing colour"); eq(sk.barBg.colorTexture[4], 0.25)
_G.EllesmereUI = nil
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
