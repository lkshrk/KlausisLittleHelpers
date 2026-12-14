local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Givers.lua"); addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Core/Guidance/Game.lua"); addon("Features/RepFinder/Map.lua")
for _, f in ipairs({ "Style", "QuestRow", "ItemEntry", "DetailBody", "DetailMapButton", "DetailPage" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { GREEN_FONT_COLOR = rawget(_G, "GREEN_FONT_COLOR"), GetQuestDifficultyColor = rawget(_G, "GetQuestDifficultyColor"), C_Map = rawget(_G, "C_Map") }
local NOWHERE = 999
_G.C_Map = { GetMapInfo = function(m) return m and m ~= NOWHERE and {} or nil end, SetUserWaypoint = function() end,
    ClearUserWaypoint = function() end }
saved.UiMapPoint, saved.C_SuperTrack = rawget(_G, "UiMapPoint"), rawget(_G, "C_SuperTrack")
_G.UiMapPoint = { CreateFromCoordinates = function() return {} end }
_G.C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
_G.GREEN_FONT_COLOR = { r = 0.1, g = 1, b = 0.1 }
_G.GetQuestDifficultyColor = function(level) return level >= 58 and { r = 1, g = 0.5, b = 0.25 } or { r = 0.25, g = 0.75, b = 0.25 } end
local S = ns.RepFinder.UI.Style
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local function MapTip(page)
    local got, show = {}, ns.UI.ShowLinesTooltip
    ns.UI.ShowLinesTooltip = function(owner, lines) eq(owner, page.mapButton); got = lines end
    env.Fire(page.mapButton, "OnEnter")
    ns.UI.ShowLinesTooltip = show
    env.Fire(page.mapButton, "OnLeave")
    local t = {}
    for _, l in ipairs(got) do t[#t + 1] = l.left end
    if got[1] then eq(got[1].gold, true, "the tooltip title is gold"); eq(got[1].header, nil) end
    return table.concat(t, "|")
end
local function top(frame) return anchor(frame, "TOPLEFT")[5] end
local function left(frame) return anchor(frame, "TOPLEFT")[4] end
local function Titles(page)
    local t = {}
    for _, s in ipairs(page:Sections()) do t[#t + 1] = s.titleText end
    return table.concat(t, ",")
end
local function Section(page, title)
    for _, s in ipairs(page:Sections()) do
        if s.titleText == title then return s end
    end
end
local function Texts(frame, out)
    out = out or {}
    for _, c in ipairs(frame.children) do
        if c.kind == "FontString" and c.shown then out[#out + 1] = c.text end
        if c.children then Texts(c, out) end
    end
    return out
end

local looks, onLooks = {}, ns.UI.OnLooksChanged
ns.UI.OnLooksChanged = function(t) if type(t) == "function" then looks[#looks + 1] = t end return onLooks(t) end
local hit = {}
_G.TomTom = { AddWaypoint = function() end }
local page = ns.RepFinder.UI.DetailPage(UIParent, {
    onMap = function(r) hit.map = r.id end, onPrereqMap = function(req) hit.prereq = req end })
eq(page.template, nil, "a plain frame, no inset art")
local raise = ns.UI.Palette.raise
ok(math.abs(page.bg.colorTexture[1] - raise[1]) < 1e-6, "the tile fill of the overview rows"); ok(math.abs(page.bg.colorTexture[4] - 0.6) < 1e-6, "at 0.6")
page.scroll:SetWidth(412); env.Fire(page.scroll, "OnSizeChanged", 412, 234)
eq(page.scroll:ContentWidth(), 404, "the body is 404 px wide inside")
local fm = { faction = { id = 2747, name = "Cenarion Circle" }, groups = { zones = {}, repeatable = {}, later = {} } }
local rec = { id = 91696, name = "Open Season", rep = 500, questLevel = 58, level = 55, repeatable = false,
    objective = "Escort the Barkskin Matriarch out of Deadwood Den.", giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Barkskin Matriarch", zone = "Mount Hyjal" },
    requirements = { { kind = "level", text = "Requires level 55", met = true }, { kind = "quest", text = "Complete Barkskin Breakout", met = false } },
    items = { { id = 1, name = "Deadwood Key", have = 0, icon = 1 } }, canStart = false,
    chain = { { id = 91698, name = "Barkskin Breakout", state = "todo" }, { id = 91696, name = "Open Season", state = "current" } },
    hint = { text = "Held in the Barkskin Cage." },
    losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 } } }
local view = {}
page:Update(rec, fm, view)

eq(page.title.text, "Open Season"); eq(page.title.textColor[1], 1); eq(page.title.textColor[2], 0.5, "title in the quest level's difficulty colour, like the row"); eq(page.title.font[2], 16, "quest title in the heading role")
eq(anchor(page.title, "TOPLEFT")[4], 34); eq(top(page.title), -10, "title at 34, 10, after the state icon")
local si = page.stateIcon
eq(si.iconName, "lockQuest", "the state icon is the list row's icon"); eq(si.file, "Interface\\LFGFrame\\UI-LFG-ICON-LOCK"); eq(si.width, 16); eq(si.height, 16)
local sp = anchor(si, "LEFT"); eq(sp[2], page); eq(sp[3], "TOPLEFT"); eq(sp[4], 14); eq(sp[5], -19, "at PAD_X, centred on the title line")
eq(page.title.wordWrap, false)
eq(page.rep.text, "+500"); eq(page.rep.textColor[2], 1, "reputation in GREEN_FONT_COLOR"); eq(page.rep.textColor[1], 0.1)
eq(page.loss.shown, true, "a quest that lowers a reputation flags it beside the number")
eq(page.loss.width, 14); eq(anchor(page.loss, "RIGHT")[2], page.rep); eq(anchor(page.loss, "RIGHT")[4], -4)
eq(page.loss.icon.file, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", "the repLoss texture")
eq(anchor(page.loss.icon, "CENTER")[2], page.loss); eq(anchor(page.loss.icon, "CENTER")[5], 0, "centred through the shared loss helper")
eq(anchor(page.title, "RIGHT"), nil, "the title is sized, not stretched"); eq(page.title.width, 55, "a short title is as wide as its text")
local lines; local showLines = ns.UI.ShowLinesTooltip
ns.UI.ShowLinesTooltip = function(_, l) lines = l end
env.Fire(page.loss, "OnEnter"); eq(lines[1].left, "Lowers reputation"); eq(lines[2].left, "Magram Clan Centaur -100", "the row's loss tooltip")
env.Fire(page.loss, "OnLeave")
eq(page.meta.text, "Level 58 \194\183 Mount Hyjal", "the quest level in plain white, then the zone")
eq(page.meta.text:find("Repeatable", 1, true), nil)
eq(anchor(page.meta, "TOPLEFT")[4], 14); eq(top(page.meta), -34); eq(page.meta.font[2], 10)
eq(top(page.rule), -52, "a rule under the header"); eq(page.rule.height, 1)
eq(anchor(page.rule, "TOPRIGHT")[4], -14)
local pl = ns.UI.Palette.line; eq(page.rule.colorTexture[1], pl[1]); eq(page.rule.colorTexture[4], 1, "the palette line, like every rule")

eq(Titles(page), "Objectives,Start,Required items,Notes,Requirements,Reputation")
eq(Section(page, "Objectives").column, "full", "the objective spans both columns")
for _, t in ipairs({ "Start", "Required items", "Notes" }) do eq(Section(page, t).column, "left", t .. " in the left column") end
for _, t in ipairs({ "Requirements", "Reputation" }) do eq(Section(page, t).column, "right", t .. " in the right column") end
local obj, start, bring, notes = Section(page, "Objectives").section, Section(page, "Start").section, Section(page, "Required items").section, Section(page, "Notes").section
local reqs, repSec = Section(page, "Requirements").section, Section(page, "Reputation").section
eq(top(obj), 0); eq(left(obj), 0); eq(obj.width, 404, "the objective gets the full width"); eq(obj.text.width, 400, "its text stops at 400")
eq(obj.title.font[2], 12); eq(obj.title.textColor[2], 0.82, "heading gold 12"); eq(obj.text.textColor[1], 1, "text white")
eq(obj.headerHeight, 14, "14 px headings")
eq(top(start), top(obj) - obj.height - 14, "columns start 14 px under the objective"); eq(top(reqs), top(start))
eq(left(start), 0); eq(left(reqs), 210, "the right column at 210"); eq(start.width, 194); eq(reqs.width, 194)
eq(top(bring), top(start) - start.height - 14, "14 px between sections"); eq(top(notes), top(bring) - bring.height - 14)
eq(top(repSec), top(reqs) - reqs.height - 14)
eq(notes.icon == nil or notes.icon.shown == false, true, "Notes has no icon, like the other headings")
eq(page:SectionText("Start"), "Barkskin Matriarch (Mount Hyjal)")
local UNKNOWN_NEED = "/|cff" .. ns.UI.HexCode(ns.UI.Style.Color("grey")) .. "?|r"
eq(page:SectionText("Required items"), "Deadwood Key 0/?", "an unknown amount needed reads ?")
eq(#page.reqLines, 2); eq(page.reqLines[1].text.text, "Requires level 55"); eq(top(page.reqLines[2]), -18, "18 px requirement lines")
eq(page.reqLines[1].width, 194)
eq(page.reqLines[1].status.width, 12, "12 px requirement icons in the pane"); eq(page.reqLines[1].text.wordWrap, true)
eq(#page.items, 1); eq(page.items[1].itemID, 1); eq(page.items[1].width, 147); eq(page.items[1].height, 41)
eq(page.items[1].count.text, "0" .. UNKNOWN_NEED); eq(page.items[1].count.shown, true)
local ip = anchor(page.items[1], "TOPLEFT"); eq(ip[2], bring.body); eq(ip[4], 0, "flush with the content edge so the scroll frame does not clip the icon"); eq(ip[5], -1)
eq(bring.bodyHeight, 42)
eq(#page.repLines, 2, "the open faction first, then each loss")
eq(page.repLines[1].name.text, "Cenarion Circle"); eq(page.repLines[1].amount.text, "+500"); eq(page.repLines[1].amount.textColor[2], 1)
eq(page.repLines[1].icon.shown, false, "no warning on a gain line")
eq(page.repLines[2].name.text, "Magram Clan Centaur"); eq(page.repLines[2].amount.text, "-100")
local rr, rg = S.Color("red"); eq(page.repLines[2].amount.textColor[1], rr); eq(page.repLines[2].amount.textColor[2], rg)
eq(page.repLines[2].icon.shown, true, "a warning on a loss line"); eq(top(page.repLines[2]), -18)
local bi = anchor(page.repLines[2].icon, "CENTER"); eq(bi[2], page.repLines[2]); eq(bi[3], "LEFT"); eq(bi[4], 7, "centred in its 14 px slot"); eq(bi[5], 0)
eq(page.repLines[1].amount.justifyH, "RIGHT"); eq(anchor(page.repLines[1].amount, "RIGHT")[2], page.repLines[1])
eq(page.repLines[1].width, 194)
env.tooltip.shown = false; env.Fire(page.repLines[2].nameHit, "OnEnter"); eq(env.tooltip.shown, false, "a rep line name that fits has no tooltip")
page.repLines[2]:Set(string.rep("Long Faction ", 4), -100)
env.Fire(page.repLines[2].nameHit, "OnEnter"); eq(env.tooltip.text, string.rep("Long Faction ", 4), "a cut faction name shows in full"); env.Fire(page.repLines[2].nameHit, "OnLeave")
eq(anchor(page.repLines[2].nameHit, "TOPLEFT")[2], page.repLines[2].name)
eq(page:SectionText("Reputation"), "Cenarion Circle +500\nMagram Clan Centaur -100")

eq(page.footer, nil, "no footer"); eq(page.routeButton, nil); eq(page.chainToggle, nil)
local mb = page.mapButton
eq(mb.parent, page, "the map pin sits in the header, outside the scrolling body"); eq(mb.width, 20); eq(mb.height, 20)
eq(mb.template, nil, "an icon button, not the Show on Map text button"); eq(mb.text, nil)
eq(env.atlases["Waypoint-MapPin-Untracked"], nil); eq(mb.dot, true); eq(mb.icon.colorTexture[1], 1, "the pin without art is the shared dot"); eq(mb.icon.width, ns.UI.Textures.DOT)
local mp = anchor(mb, "LEFT"); eq(mp[2], page.title); eq(mp[3], "RIGHT"); eq(mp[4], 6, "the pin follows the quest name")
eq(anchor(mb, "TOPRIGHT"), nil, "not in the corner")
local rp2 = anchor(page.rep, "RIGHT"); eq(rp2[2], page); eq(rp2[3], "TOPRIGHT"); eq(rp2[4], -14); eq(rp2[5], -19, "the rep at the right edge, on the title line")
page:SetWidth(440); page:Update({ id = 7, name = string.rep("Long ", 40), rep = 500, requirements = {}, items = {}, chain = {}, canStart = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal" } }, fm, view)
eq(page.title.width, 440 - 28 - 20 - 8 - 20 - 6 - 20, "a long title stops so the state icon, the pin and the rep still fit")
page:Update({ id = 7, name = string.rep("Long ", 40), rep = 500, requirements = {}, items = {}, chain = {}, canStart = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal" },
    losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 } } }, fm, view)
eq(page.title.width, 440 - 28 - 20 - 8 - 20 - 6 - 20 - 18, "and leaves room for the loss icon")
page:SetWidth(0); page:Update(rec, fm, view)
eq(mb.icon.atlas, nil); eq(mb.iconName, nil, "no pin texture on a client without the atlas")
eq(mb.icon.shown, true, "a plain fallback dot instead"); eq(mb.icon.colorTexture ~= nil, true)
eq(anchor(page.scroll, "TOPLEFT")[5], -62, "the body starts under the rule"); eq(anchor(page.scroll, "BOTTOMRIGHT")[5], 10, "and runs to the inset's bottom")
eq(anchor(page.scroll, "TOPLEFT")[4], 14); eq(anchor(page.scroll, "BOTTOMRIGHT")[4], -6)
eq(mb:IsEnabled(), true); eq(mb.icon.alpha, ns.UI.IDLE_ALPHA, "idle-dimmed")
_G.TomTom = nil
mb:Update(rec)
eq(mb:IsEnabled(), true, "without TomTom the pin uses the game's own waypoint")
eq(MapTip(page), "Barkskin Matriarch|50.0, 50.0|Click to mark on the map.", "and names its target as usual")
hit.map = nil; env.Fire(mb, "OnClick"); eq(hit.map, rec.id, "the map handler runs without TomTom")
_G.TomTom = { AddWaypoint = function() end }
mb:Update(rec)
env.Fire(mb, "OnEnter"); eq(mb.icon.alpha, 1, "bright on hover"); env.Fire(mb, "OnLeave"); eq(mb.icon.alpha, 0.6)
local function Has(frame, kind, text)
    for _, c in ipairs(frame.children) do
        if c.kind == kind and (text == nil or c.text == text) then return true end
        if c.children and Has(c, kind, text) then return true end
    end
end
eq(Has(page, "Button", "Show on Map"), nil, "no Show on Map text button left")
page.scroll:SetContentHeight(900); page.scroll:SetScroll(120); page:Update(rec, fm, view); eq(page.scroll:GetScroll(), 120, "same quest keeps the scroll")

page:Update({ id = 1, name = "Pouches", rep = 1500, repeatable = true, requirements = {}, items = {}, chain = {}, canStart = true,
    giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal", zone = "Azshara" }, time = 95 }, fm, view)
eq(page.scroll:GetScroll(), 0, "a new quest scrolls to the top")
eq(page.rep.text, "+1,500"); eq(page.meta.text, "Azshara", "no level part when the level is unknown, and no state words")
eq(page.stateIcon.iconName, "questRepeatableNow", "a repeatable to pick up shows the blue !")
local realApply = ns.UI.Textures.Apply
ns.UI.Textures.Apply = function() return false end
page:Update({ id = 2, name = "Dot", rep = 10, requirements = {}, items = {}, chain = {}, canStart = true, giver = {} }, fm, view)
eq(page.stateIcon.colorTexture[1], 1, "a state icon that cannot draw shows the plain dot"); eq(page.stateIcon.width, ns.UI.Textures.DOT)
ns.UI.Textures.Apply = realApply
page:Update({ id = 1, name = "Pouches", rep = 1500, repeatable = true, requirements = {}, items = {}, chain = {}, canStart = true,
    giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal", zone = "Azshara" }, time = 95 }, fm, view)
eq(page.loss.shown, false)
eq(#page.reqLines, 0); eq(#page.items, 0); eq(#page.repLines, 0); eq(page:SectionText("Reputation"), nil, "no losses, no Reputation section")
eq(MapTip(page), "Ekkal|50.0, 50.0" .. ns.UI.Style.SEP .. "2 min away|Click to mark on the map.", "the giver and its travel time in the tooltip")
do
    local provider = ns.Waypoints.Provider
    ns.Waypoints.Provider = function() return nil end
    eq(MapTip(page), "Ekkal|50.0, 50.0" .. ns.UI.Style.SEP .. "2 min away|No waypoint addon or game waypoint to mark with.", "no provider: the tooltip says what the pin does")
    ns.Waypoints.Provider = provider
end
env.Fire(page.mapButton, "OnClick"); eq(hit.map, 1)
page:Update({ id = 1, name = "Pouches", rep = 1500, requirements = {}, items = {}, chain = {}, canStart = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal" }, time = math.huge }, fm, view)
eq(MapTip(page), "Ekkal|50.0, 50.0|Click to mark on the map.", "no time when the travel time is unknown")
page:Update({ id = 1, name = "Pouches", rep = 1500, requirements = {}, items = {}, chain = {}, canStart = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Ekkal" }, time = 20 }, fm, view)
eq(MapTip(page), "Ekkal|50.0, 50.0" .. ns.UI.Style.SEP .. "<1 min away|Click to mark on the map.")

page:Update({ id = 2, name = "Item", rep = 1, requirements = {}, items = {}, chain = {}, startItem = { id = 7, name = "Totem", have = 1 } }, fm, view)
eq(page:SectionText("Start"), "Use Totem from your bags.", "a held start item says what to do with it"); eq(#page.items, 0, "and shows no item entry")
page:Update({ id = 2, name = "Item", rep = 1, requirements = {}, items = {}, chain = {}, startItem = { id = 7, name = "Totem", have = 0 } }, fm, view)
eq(page.mapButton:IsEnabled(), false); eq(page.mapButton.icon.alpha, 0.35, "dimmed while disabled")
eq(MapTip(page), "Map location|No map location known.", "explain the missing target")
eq(page:SectionText("Start"), "Totem", "an item-started quest shows its item under Start")
eq(Section(page, "Start").column, "left")
eq(#page.items, 1); eq(page.items[1].label.text, "Totem"); eq(page.items[1].itemID, 7)
eq(page.items[1].count.shown, false, "the start item shows no count")
local tipped; local showItem = ns.UI.ShowItemTooltip
ns.UI.ShowItemTooltip = function(_, id) tipped = id end
env.Fire(page.items[1], "OnEnter"); eq(tipped, 7, "hovering the start item shows its tooltip"); env.Fire(page.items[1], "OnLeave")
ns.UI.ShowItemTooltip = showItem
eq(page.meta.text, "")
hit.map = nil; page.mapButton:Click(); eq(hit.map, nil, "an inactive map button does nothing")
eq(page:SectionText("Notes"), nil, "no drop, no source line")
local scaldaron = { name = "Scaldaron", zone = "Riverglades", mapID = 2557, x = 0.31, y = 0.73 }
page:Update({ id = 95935, name = "Hail the Dragonslayer", rep = 150, requirements = {}, items = {}, chain = {}, awaitsItem = true,
    startItem = { id = 271612, name = "Head of Scaldaron", have = 0 }, dropFrom = scaldaron }, fm, view)
eq(page:SectionText("Start"), "Head of Scaldaron")
eq(page:SectionText("Notes"), "Dropped by Scaldaron (Riverglades)", "the detail pane says where the start item drops")
eq(Section(page, "Notes").column, "left")
eq(page.mapButton:IsEnabled(), true, "shows the drop NPC on the map")
eq(MapTip(page), "Scaldaron|31.0, 73.0|Click to mark on the map.", "no time while the drop NPC is not timed")
page:Update({ id = 95935, name = "Hail the Dragonslayer", rep = 150, requirements = {}, items = {}, chain = {}, awaitsItem = true, time = 30, dropTime = 150,
    startItem = { id = 271612, name = "Head of Scaldaron", have = 0 }, dropFrom = scaldaron }, fm, view)
eq(MapTip(page), "Scaldaron|31.0, 73.0" .. ns.UI.Style.SEP .. "3 min away|Click to mark on the map.", "the drop NPC's own travel time")
hit.map = nil; page.mapButton:Click(); eq(hit.map, 95935)
page:Update({ id = 95935, name = "Hail the Dragonslayer", rep = 150, requirements = {}, items = {}, chain = {},
    startItem = { id = 271612, name = "Head of Scaldaron", have = 0 }, dropFrom = { name = "Scaldaron" } }, fm, view)
eq(page:SectionText("Notes"), "Dropped by Scaldaron", "a drop without a zone")
eq(page.mapButton:IsEnabled(), false, "an unlocated drop has no map target")
eq(MapTip(page), "Map location|No map location known.", "an unlocated drop explains the disabled pin")
page:Update({ id = 95935, name = "Hail the Dragonslayer", rep = 150, requirements = {}, items = {}, chain = {}, awaitsItem = true, dropTime = 150,
    startItem = { id = 271612, name = "Head of Scaldaron", have = 0 }, dropFrom = { name = "Scaldaron" } }, fm, view)
eq(MapTip(page), "Map location|No map location known."); eq(page.mapButton:IsEnabled(), false)
page:Update({ id = 95935, name = "Hail the Dragonslayer", rep = 150, requirements = {}, items = {}, chain = {}, inProgress = true,
    startItem = { id = 271612, name = "Head of Scaldaron", have = 0 }, dropFrom = scaldaron }, fm, view)
eq(page:SectionText("Notes"), nil, "no drop line once the quest is in the log")
local function Drop(d)
    page:Update({ id = 8308, name = "Letter", rep = 1, requirements = {}, items = {}, chain = {},
        startItem = { id = 20461, name = "Lost Letter", have = 0 }, dropFrom = d }, fm, view)
    return page:SectionText("Notes")
end
eq(Drop({ name = "Hive'Ashi Stinger", zone = "Silithus", others = 2 }), "Dropped by Hive'Ashi Stinger (Silithus) and 2 others")
eq(Drop({ name = "Skullsplitter Mystic", others = 1 }), "Dropped by Skullsplitter Mystic and 1 other")
eq(Drop({ name = "A Dusty Tome", object = 179547, others = 0 }), "Contained in A Dusty Tome", "an object source")
page:Update({ id = 21, name = "Bring", rep = 1, requirements = {}, chain = {}, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "G" }, items = { { id = 7, name = "Totem", have = 2 } } }, fm, view)
eq(page.items[1].count.shown, true, "a recycled start item entry shows its count again"); eq(page.items[1].count.text, "2" .. UNKNOWN_NEED)

page:Update({ id = 4, name = "Logged", rep = 1, requirements = {}, items = {}, chain = {}, inProgress = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Giver" } }, fm, view)
eq(page.mapButton:IsEnabled(), true, "an in-progress quest without a known finisher shows its giver")
eq(MapTip(page), "Giver|50.0, 50.0|Click to mark on the map.")
eq(page:SectionText("Start"), "Giver")
eq(page.meta.text, "", "the state is the icon, not words"); eq(page.stateIcon.iconName, "questInProgress")
page:Update({ id = 5, name = "Logged", rep = 1, requirements = {}, items = {}, chain = {}, inProgress = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Giver" },
    finisher = { mapID = 1447, x = 0.5, y = 0.5, name = "Ender", zone = "Felwood" }, time = 60 }, fm, view)
hit.map = nil; page.mapButton:Click(); eq(hit.map, 5, "an in-progress quest shows its finisher")
eq(page:SectionText("End"), "Ender (Felwood)", "an in-progress quest names its finisher")
eq(MapTip(page), "Ender|50.0, 50.0|Click to mark on the map.", "the finisher, without the giver's travel time")
local lost = { id = 6, name = "Deep", rep = 1, requirements = {}, items = {}, chain = {}, canStart = true,
    giver = { mapID = NOWHERE, x = 0.5, y = 0.5, name = "Lost", zone = "Old Dungeon" }, time = 60 }
page:Update(lost, fm, view)
eq(page.mapButton:IsEnabled(), false, "a giver on a map this client lacks, with no entrance, leaves the pin inactive")
eq(MapTip(page), "Lost|No map location known.", "and its tooltip says why")
hit.map = nil; env.Fire(page.mapButton, "OnClick"); eq(hit.map, nil, "an unmappable target never invokes the map handler")
ns.Data.RepHints = { [77] = { entrance = { mapID = 1444, x = 0.5, y = 0.5, name = "Old Dungeon entrance" } } }
lost.giver.npcId = 77; lost.hint = ns.Data.RepHints[77]; page:Update(lost, fm, view)
eq(page.mapButton:IsEnabled(), true, "a known entrance makes the giver mappable")
eq(MapTip(page), "Lost via Old Dungeon entrance|50.0, 50.0" .. ns.UI.Style.SEP .. "1 min away|Click to mark on the map.")
env.combat = true
eq(MapTip(page), "Lost via Old Dungeon entrance|50.0, 50.0" .. ns.UI.Style.SEP .. "1 min away|Click to mark on the map.|Runs after combat.", "in combat the tooltip says the mark waits")
lost.hint = nil; ns.Data.RepHints = nil; page:Update(lost, fm, view)
eq(MapTip(page), "Lost|No map location known.", "no combat line on an inactive pin")
env.combat = false

page:Update(nil, fm, view); eq(page.shown, false, "no quest hides the pane"); eq(page.empty, nil, "no empty text of its own")
eq(page.title.shown, false); eq(page.mapButton.shown, false); eq(page.scroll.shown, false); eq(page.rule.shown, false); eq(page.loss.shown, false)
eq(#page:Sections(), 0)
page:Update(rec, fm, view); eq(page.shown, true); eq(page.title.shown, true); eq(page.scroll.shown, true); eq(page.mapButton.shown, true)

page.scroll:SetWidth(308); env.Fire(page.scroll, "OnSizeChanged", 308, 234)
eq(Titles(page), "Objectives,Start,Required items,Notes,Requirements,Reputation", "a narrow body keeps the order")
for _, s in ipairs(page:Sections()) do eq(left(s.section), 0, s.titleText .. " in one column"); eq(s.section.width, 300) end
local secs = page:Sections()
for i = 2, #secs do eq(top(secs[i].section), top(secs[i - 1].section) - secs[i - 1].section.height - 14, "stacked " .. i) end
eq(page.reqLines[1].width, 300)
page.scroll:SetWidth(412); env.Fire(page.scroll, "OnSizeChanged", 412, 234)
eq(left(Section(page, "Requirements").section), 210, "two columns again")

local long = string.rep("x", 400)
page:Update({ id = 3, name = "Long", rep = 1, requirements = {}, chain = {}, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "A" }, objective = long,
    items = { { id = 2, name = "Pelt", have = 1, need = 8 }, { id = 3, name = "Key", have = 2, icon = 5 } } }, fm, view)
eq(Section(page, "Objectives").section.height, 14 + 4 + 12 * 5, "a long objective wraps in full")
eq(page.scroll.contentHeight > 234, true, "long content scrolls")
eq(page.items[1].count.text, "1/8"); eq(page.items[2].count.text, "2" .. UNKNOWN_NEED, "a recycled entry shows its own count")
eq(top(page.items[2]), -(1 + 41 + 4), "one item per row, 4 px apart"); eq(left(page.items[2]), 0)
eq(Section(page, "Required items").section.bodyHeight, 1 + 41 + 4 + 41)
page:Update({ id = 31, name = "Gated", rep = 1, chain = {}, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "A" }, requirements = {
    { text = string.rep("y", 60), met = false }, { text = "Short", met = true } } }, fm, view)
eq(page.reqLines[1].text.width, 194 - 12 - 6, "the text wraps to the column minus icon and gap")
eq(page.reqLines[1].height, 30, "a long requirement wraps to two lines")
eq(top(page.reqLines[2]), -30, "the next line starts below it"); eq(page.reqLines[2].height, 18)
eq(Section(page, "Requirements").section.bodyHeight, 48)
local function FireLooks() for _, fn in ipairs(looks) do fn() end end
page.scroll:SetContentHeight(900); page.scroll:SetScroll(10)
page.reqLines[1].text.GetStringHeight = function() return 36 end
FireLooks()
eq(top(page.reqLines[2]), -42, "a looks change re-stacks the body by the new heights"); eq(page.scroll:GetScroll(), 10, "and keeps the scroll")
page:Hide(); page.reqLines[1].text.GetStringHeight = function() return 48 end
FireLooks(); eq(top(page.reqLines[2]), -42, "no relayout while the page is hidden"); page:Show()
page.reqLines[1].text.GetStringHeight = nil

page:Update({ id = 9, name = "Costly", rep = 10, canStart = true, chain = {},
    losses = { { id = 92, name = "Magram Clan Centaur", amount = 100 }, { id = 21, amount = 1500 } } }, fm, view)
eq(page:SectionText("Reputation"), "Cenarion Circle +10\nMagram Clan Centaur -100\nFaction 21 -1,500")
eq(#page.repLines, 3)
page:Update({ id = 10, name = "Plain", rep = 10, canStart = true, chain = {} }, fm, view)
eq(page:SectionText("Reputation"), nil, "no losses, no section"); eq(#page.repLines, 0)

local magram = { faction = { id = 93, name = "Magram Clan Centaur" }, groups = { zones = {}, repeatable = {}, later = {} } }
local kolkar = { id = 181, name = "Assault on the Kolkar", rep = 0, outside = true, canStart = true, chain = {},
    giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Warug", zone = "Desolace" } }
page:Update(kolkar, magram, view)
eq(page.rep.text, "+0", "an outside step shows +0, like a gain line"); eq(page.rep.font[2], 16, "in the gain line font")
local gyr, gyg = S.Color("grey"); eq(page.rep.textColor[1], gyr, "in grey, not green"); eq(page.rep.textColor[2], gyg)
eq(page.mapButton:IsEnabled(), true, "the map pin works for an outside step")
local ekkal = { name = "Ekkal", mapID = 1447, x = 0.4, y = 0.4 }
local pre = { kind = "quest", text = "Complete Of Friend and Fur", met = false, questId = 151, need = "Of Friend and Fur",
    outside = "available", stateText = "To pick up now", mappable = true, giver = ekkal }
local blocked = { kind = "quest", text = "Complete Barkskin Breakout", met = false, outside = "progress", stateText = "In progress", mappable = false, giver = ekkal }
page:Update({ id = 150, name = "Sweetpaw Jam", rep = 30, chain = {}, items = {}, requirements = { pre, blocked } }, magram, view)
lines = nil; env.Fire(page.reqLines[1], "OnEnter"); eq(lines[1].left, "Ekkal", "the destination title")
eq(lines[1].gold, true); eq(lines[2].left, "40.0, 40.0"); eq(lines[2].grey, nil); eq(lines[3].grey, true)
local oi = page.reqLines[1].outsideIcon
eq(oi.shown, true); eq(oi.icon.iconName, "questAvailable", "the outside state icon"); eq(oi.width, 12, "as small as the line's status icon")
eq(anchor(oi, "TOPRIGHT")[2], page.reqLines[1], "at the line end"); eq(anchor(oi, "TOPRIGHT")[3], "TOPRIGHT")
env.Fire(oi, "OnEnter"); eq(env.tooltip.text, "To pick up now", "its tooltip carries the words"); env.Fire(oi, "OnLeave")
local oi2 = page.reqLines[2].outsideIcon; eq(oi2.icon.iconName, "questInProgress")
env.Fire(oi2, "OnEnter"); eq(env.tooltip.text, "In progress"); env.Fire(oi2, "OnLeave")
ok(page.reqLines[1].text.width < page.reqLines[1].width - 14 - 8, "the text leaves room for the icon")
eq(page.reqLines[1].text.textColor[2], (select(2, ns.UI.Style.Color("red"))), "the unmet text stays red on hover")
env.Fire(page.reqLines[1], "OnLeave")
hit.prereq = nil; env.Fire(page.reqLines[1], "OnMouseUp", "RightButton"); eq(hit.prereq, nil, "only a left click")
env.Fire(page.reqLines[1], "OnMouseUp", "LeftButton"); eq(hit.prereq, pre, "a click marks the prerequisite's giver")
env.Fire(page.reqLines[2], "OnMouseUp", "LeftButton"); eq(hit.prereq, pre, "a prerequisite not available now is not clickable")
local far = { kind = "quest", text = "Complete Far Away", met = false, questId = 152, need = "Far Away",
    outside = "available", stateText = "To pick up now", mappable = true, giver = { name = "Lost", mapID = NOWHERE } }
page:Update({ id = 151, name = "Far Jam", rep = 30, chain = {}, items = {}, requirements = { far } }, magram, view)
eq(page.reqLines[1].mouse, false, "a prerequisite giver with no map location is not clickable")
lines = nil; env.Fire(page.reqLines[1], "OnEnter"); eq(lines, nil, "and offers no map mark")
hit.prereq = nil; env.Fire(page.reqLines[1], "OnMouseUp", "LeftButton"); eq(hit.prereq, nil, "a click does nothing")
env.Fire(page.reqLines[1], "OnLeave")
page:Update(kolkar, magram, view)
local raid = { id = 192, name = "Raid the Magram", rep = 0, outside = true, canStart = true, chain = {}, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "Warug" },
    losses = { { id = 93, name = "Magram Clan Centaur", amount = 500 }, { id = 92, name = "Gelkis Clan Centaur", amount = 20 } } }
page:Update(raid, magram, view)
eq(page.rep.text, "-500", "a loss to the open faction replaces +0"); eq(page.rep.font[2], 16)
eq(page.rep.textColor[1], rr, "in the loss red"); eq(page.rep.textColor[2], rg)
eq(page:SectionText("Reputation"), "Magram Clan Centaur -500\nGelkis Clan Centaur -20", "the open faction's net loss first, no duplicate")
eq(page.repLines[1].icon.shown, true); eq(page.repLines[2].icon.shown, true)
raid.outside = nil; page:Update(raid, magram, view)
eq(page.rep.text, "-500", "a faction quest with a net loss shows it too")
page:Update({ id = 193, name = "Other loss", rep = 0, outside = true, canStart = true, chain = {}, losses = { { id = 92, name = "Gelkis Clan Centaur", amount = 20 } } }, magram, view)
eq(page.rep.text, "+0", "a loss to another faction keeps +0"); eq(page.loss.shown, true)
eq(page:SectionText("Reputation"), "Gelkis Clan Centaur -20", "an unchanged open faction gets no line")
page:Update({ id = 195, name = "Net gain", rep = 500, canStart = true, chain = {}, losses = { { id = 93, name = "Magram Clan Centaur", amount = 100 } } }, magram, view)
eq(page.rep.text, "+400"); eq(page:SectionText("Reputation"), "Magram Clan Centaur +400", "one line with the net gain")
eq(page.loss.shown, false, "an own loss smaller than the gain shows no warning")
page:Update({ id = 194, name = "Even", rep = 100, canStart = true, chain = {}, losses = { { id = 93, name = "Magram Clan Centaur", amount = 100 } } }, magram, view)
eq(page.rep.text, "+0"); eq(page.loss.shown, false, "an own loss that nets to 0 shows no warning"); eq(page:SectionText("Reputation"), nil)
eq(page.title.width, 20, "the title keeps its own width")
page:Update({ id = 9, name = "Costly", rep = 10, canStart = true, chain = {} }, magram, view)
eq(page.rep.text, "+10", "a faction quest shows its gain again"); eq(page.rep.textColor[2], 1)

local step = { id = 300, name = "The Corrupter", chainName = "Corruption in Desolace", rep = 100, canStart = true, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "G" },
    chainRep = { remaining = 900, total = 1250, done = 1, count = 4 },
    entry = { key = 299, chain = { { id = 299, state = "done", rep = 350 }, { id = 300, state = "current", rep = 100 }, { id = 301, state = "todo", rep = 800 } } } }
page:Update(step, fm, view)
eq(page.title.text, "The Corrupter", "the quest's own name, never the chain name")
eq(page.rep.text, "+100", "the header shows the quest's own rep")
local all = table.concat(Texts(page), "|")
eq(all:find("900", 1, true), nil, "no chain sum anywhere in the pane"); eq(all:find("1,250", 1, true), nil)
eq(all:find("Corruption in Desolace", 1, true), nil)

lines = nil; env.Fire(page.titleHit, "OnEnter")
eq(lines[1].left, "The Corrupter"); eq(lines[1].gold, true, "the title hover names the quest in gold")
eq(lines[2].left, "To pick up now", "and gives the state in words"); eq(lines[3], nil, "no meta line when nothing is cut"); env.Fire(page.titleHit, "OnLeave")
page:SetWidth(200)
step.giver = { mapID = 1447, x = 0.5, y = 0.5, name = "G", zone = string.rep("Far Away Zone ", 4) }; page:Update(step, fm, view)
lines = nil; env.Fire(page.titleHit, "OnEnter"); eq(lines[3].left, page.meta.text, "a cut meta joins the title tooltip"); eq(lines[3].grey, true)
env.Fire(page.titleHit, "OnLeave"); step.giver = { mapID = 1447, x = 0.5, y = 0.5, name = "G" }; page:SetWidth(0); page:Update(step, fm, view)
eq(anchor(page.titleHit, "TOPLEFT")[2], page.title); eq(anchor(page.titleHit, "TOPLEFT")[4], -20, "the hover covers the state icon")
local function StateWords(r)
    lines = nil; page:Update(r, fm, view); env.Fire(page.titleHit, "OnEnter"); env.Fire(page.titleHit, "OnLeave")
    return lines[2].left
end
local base = { name = "S", rep = 1, chain = {}, giver = { mapID = 1447, x = 0.5, y = 0.5, name = "G" } }
local function With(t) local r = {}; for k, v in pairs(base) do r[k] = v end; for k, v in pairs(t) do r[k] = v end; return r end
eq(StateWords(With({ id = 401, canStart = false })), "Not available yet")
eq(StateWords(With({ id = 402, canStart = true, repeatable = true })), "Repeatable, to pick up now")
eq(StateWords(With({ id = 403, inProgress = true })), "In progress")
eq(StateWords(With({ id = 404, inProgress = true, complete = true })), "Ready to turn in")
eq(StateWords(With({ id = 405, inProgress = true, complete = true, repeatable = true })), "Repeatable, ready to turn in")
eq(StateWords(With({ id = 406, startItem = { id = 7, name = "Totem" }, awaitsItem = true })), "Starts from an item")
eq(StateWords(With({ id = 407, startItem = { id = 7, name = "Totem" }, canStart = false })), "Not available yet", "another unmet requirement: the lock wins")
ns.UI.ShowLinesTooltip = showLines

env.atlases["Waypoint-MapPin-Untracked"] = {}
local pinned = ns.RepFinder.UI.DetailPage(UIParent, {})
eq(pinned.mapButton.icon.atlas, "Waypoint-MapPin-Untracked", "the map pin atlas"); eq(pinned.mapButton.icon.width, 14, "drawn under its native 30 px")
env.atlases["Waypoint-MapPin-Untracked"] = nil

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local inset = ns.RepFinder.UI.DetailPage(UIParent, {})
local calls = {}
register({ Inset = function(f) calls.inset = f end, Panel = function(f, o) calls[f] = o or true end, Button = function() end,
    GetAccentColor = function() return 0.2, 0.4, 0.8 end })
for _, refresh in ipairs(looks) do refresh() end
eq(mb.iconName, "mapPin", "late skin registration replaces the fallback dot")
eq(mb.icon.width, 14, "late skin restores the pin size")
eq(calls.inset, nil, "no inset for EUI to strip"); eq(calls[inset], nil, "and no EUI panel border: content is flat")
eq(inset.rule.colorTexture[3], 0.8, "the rule in the accent, like the header rules"); eq(inset.rule.colorTexture[4], ns.UI.RULE_ALPHA)
ns.UI.OnLooksChanged = onLooks
_G.EllesmereUI = nil
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
