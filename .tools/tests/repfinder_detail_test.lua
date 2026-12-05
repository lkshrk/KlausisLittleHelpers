local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Route.lua")
for _, f in ipairs({ "Style", "ChainList", "DetailPage" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local saved = { GREEN_FONT_COLOR = rawget(_G, "GREEN_FONT_COLOR"), GetQuestDifficultyColor = rawget(_G, "GetQuestDifficultyColor") }
_G.GREEN_FONT_COLOR = { r = 0.1, g = 1, b = 0.1 }
_G.GetQuestDifficultyColor = function(level) return level >= 58 and { r = 1, g = 0.5, b = 0.25 } or { r = 0.25, g = 0.75, b = 0.25 } end
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local function top(frame) return anchor(frame, "TOPLEFT")[5] end

local hit = {}
local page = ns.RepFinder.UI.DetailPage(UIParent, { onChain = function(r) hit.chain = r.id end,
    onMap = function(r) hit.map = r.id end, onRoute = function(r) hit.route = r.id end })
eq(page.template, "InsetFrameTemplate", "a Blizzard inset without EUI")
local fm = { faction = { id = 2747 }, groups = { zones = {}, repeatable = {}, later = {} } }
local rec = { id = 91696, name = "Open Season", rep = 500, questLevel = 58, level = 55, repeatable = false,
    objective = "Escort the Barkskin Matriarch out of Deadwood Den.", giver = { name = "Barkskin Matriarch", zone = "Mount Hyjal" },
    requirements = { { kind = "level", text = "Level 55", met = true }, { kind = "quest", text = "Complete Barkskin Breakout", met = false } },
    items = { { id = 1, name = "Deadwood Key", have = 0, icon = 1 } }, canStart = false,
    chain = { { id = 91698, name = "Barkskin Breakout", state = "todo" }, { id = 91696, name = "Open Season", state = "current" } },
    hint = { text = "Held in the Barkskin Cage." } }
local view = { detailChain = {} }
page:Update(rec, fm, view)
eq(page.title.text, "Open Season"); eq(page.title.textColor[2], 0.82, "title in gold"); eq(page.title.font[2], 18, "quest title font")
eq(page.rep.text, "+500"); eq(page.rep.textColor[2], 1, "reputation in GREEN_FONT_COLOR"); eq(page.rep.textColor[1], 0.1)
eq(page.meta.text, "|cffff8040Level 58|r \194\183 Mount Hyjal", "level in its difficulty colour")
eq(page.empty.shown, false)
local titles = {}
for _, s in ipairs(page:Sections()) do titles[#titles + 1] = s.titleText end
eq(table.concat(titles, ","), "Objective,Quest giver,Requirements,Bring,Notes")
eq(page:SectionText("Quest giver"), "Barkskin Matriarch, Mount Hyjal")
eq(page:SectionText("Bring"), "Deadwood Key (0 in bags)")
local first = page:Sections()[1].section
eq(first.title.textColor[2], 0.82, "section heading in gold"); eq(first.text.textColor[1], 1, "section text white")
eq(first.text.width, 0, "no width before the pane has a size")
eq(page:Sections()[5].section.icon.shown, true, "Notes keeps its icon")
eq(#page.reqLines, 2); eq(page.reqLines[1].text.text, "Level 55")
eq(#page.items, 1); eq(page.items[1].icon.file, 1); eq(page.items[1].slot.width, 30, "item slot 30 px")
eq(page.items[1].label.text, "Deadwood Key"); eq(page.items[1].have.text, "(0 in bags)"); eq(page.items[1].have.textColor[1], 0.5)

eq(page.routeButton.text, "Route"); eq(page.routeButton.template, "UIPanelButtonTemplate"); eq(page.routeButton.height, 22)
eq(page.mapButton.text, "Show on Map"); eq(page.chainToggle.text, "Show Quest Chain")
eq(top(page.routeButton), -48, "actions sit under the meta line, outside the scroll")
eq(anchor(page.mapButton, "LEFT")[2], page.routeButton); eq(anchor(page.mapButton, "LEFT")[4], 6, "6 px apart")
eq(top(page.scroll), -78, "body starts 8 below the actions")
eq(page.routeButton:IsEnabled(), false); eq(page.mapButton:IsEnabled(), true)
env.Fire(page.routeButton, "OnEnter"); eq(env.tooltip.shown, false, "no route tooltip without a target"); env.Fire(page.routeButton, "OnLeave")
eq(page.chain.shown, false)
env.Fire(page.chainToggle, "OnClick"); eq(hit.chain, 91696)
page.routeButton:Click(); eq(hit.route, nil, "an inactive route does nothing")
view.detailChain[91696] = true; page:Update(rec, fm, view); eq(page.chainToggle.text, "Hide Quest Chain"); eq(page.chain.shown, true)
eq(page:Sections()[1].titleText, "Quest Chain", "an open chain is the first section")
eq(page.chain.lines[2].text, "2. Open Season"); eq(page.chain.lines[2].tag.text, "THIS"); eq(page.chain.lines[2].tag.shown, true)
eq(page.chain.lines[1].alpha, 0.72); eq(page.chain.lines[2].alpha, 1, "the selected quest step is white")
eq(page.chain.lines[2].arrow.shown, true); eq(page.chain.lines[1].mark.shown, false)
eq(page.chain.height, 36, "18 px per step")
local secs = page:Sections()
eq(top(secs[1].section), 0, "first section at the top")
for i = 2, #secs do eq(top(secs[i].section), top(secs[i - 1].section) - secs[i - 1].section.height - 8, "8 px above section " .. i) end
eq(top(page.reqLines[2]), -21, "requirement rows 18 + 3 px apart")
page.scroll:SetContentHeight(900); page.scroll:SetScroll(120); page:Update(rec, fm, view); eq(page.scroll:GetScroll(), 120, "same quest keeps the scroll")

page:Update({ id = 1, name = "Pouches", rep = 1500, repeatable = true, requirements = {}, items = {}, chain = {}, canStart = true, giver = { name = "Ekkal", zone = "Azshara" } }, fm, view)
eq(page.scroll:GetScroll(), 0); eq(page.chainToggle.shown, false); eq(page.routeButton:IsEnabled(), true)
eq(page.rep.text, "+1,500"); eq(page.meta.text, "Repeatable \194\183 Azshara", "no level part when the level is unknown")
eq(page.chain.shown, false); eq(#page.reqLines, 0); eq(#page.items, 0)
env.Fire(page.routeButton, "OnEnter"); eq(env.tooltip.text, "Route to Ekkal"); env.Fire(page.routeButton, "OnLeave")
env.Fire(page.routeButton, "OnClick"); eq(hit.route, 1); env.Fire(page.mapButton, "OnClick"); eq(hit.map, 1)
page:Update({ id = 2, name = "Item", rep = 1, requirements = {}, items = {}, chain = {}, startItem = { name = "Totem" } }, fm, view)
eq(page.mapButton:IsEnabled(), false); eq(page:SectionText("Starts from"), "Use Totem to start the quest.")
eq(page.meta.text, "")
hit.map = nil; page.mapButton:Click(); eq(hit.map, nil, "an inactive map button does nothing")
page:Update({ id = 4, name = "Logged", rep = 1, requirements = {}, items = {}, chain = {}, inProgress = true, giver = { name = "Giver" } }, fm, view)
eq(page.routeButton:IsEnabled(), false, "an in-progress quest without a known finisher has nothing to route to")
eq(page:SectionText("Quest giver"), "Giver")
page:Update({ id = 5, name = "Logged", rep = 1, requirements = {}, items = {}, chain = {}, inProgress = true, giver = { name = "Giver" },
    finisher = { name = "Ender", zone = "Felwood" } }, fm, view)
eq(page.routeButton:IsEnabled(), true, "an in-progress quest routes to its finisher"); page.routeButton:Click(); eq(hit.route, 5)
eq(page:SectionText("Turn in to"), "Ender, Felwood", "an in-progress quest names its finisher")
env.Fire(page.routeButton, "OnEnter"); eq(env.tooltip.text, "Route to Ender to turn in"); env.Fire(page.routeButton, "OnLeave")
page:Update(nil, fm, view); eq(page.empty.text, "No quests left for this faction."); eq(page.empty.shown, true)
eq(page.title.shown, false); eq(page.routeButton.shown, false); eq(page.scroll.shown, false); eq(#page:Sections(), 0)
page:Update(nil, { faction = fm.faction, groups = { zones = {}, repeatable = {}, later = { rec } } }, view)
eq(page.empty.text, "Nothing to pick up right now.", "quests left that cannot start yet")
page:Update(nil, { faction = fm.faction, groups = { zones = {}, repeatable = { { id = 9, canStart = true } }, later = {} } }, view)
eq(page.empty.text, "Only repeatable quests right now.", "a repeatable can be picked up")
page:Update(rec, fm, view); eq(page.title.shown, true); eq(page.scroll.shown, true); eq(page.empty.shown, false)

page.scroll:SetWidth(408); env.Fire(page.scroll, "OnSizeChanged", 408, 300)
eq(page:Sections()[1].section.width, 392, "a size change lays the sections out again")
eq(page.reqLines[1].width, 392); eq(page.chain.width, 392)
page.scroll:SetWidth(808); env.Fire(page.scroll, "OnSizeChanged", 808, 300)
eq(page:Sections()[2].section.text.width, 400, "body text stops at 400 px")
local long = string.rep("x", 200)
page:Update({ id = 3, name = "Long", rep = 1, requirements = {}, chain = {}, giver = { name = "A" },
    items = { { id = 2, name = long, have = 1 }, { id = 3, name = "Key", have = 2, icon = 5 } } }, fm, view)
local item = page.items[1]
eq(item.label.width, 792 - 30 - 8 - 80, "a long item name is cut"); eq(item.label.wordWrap, false)
eq(item.placeholder.shown, true, "placeholder without an icon"); eq(page.items[2].placeholder.shown, false)
eq(top(page.items[2]), -(30 + 4), "one item per line")
local edges = 0
for _, r in ipairs({ item.slot:GetRegions() }) do
    if r.layer == "BORDER" then edges = edges + 1; eq(r.colorTexture[1], 0, "black slot border") end
end
eq(edges, 4, "slot has a 1 px border")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local inset = ns.RepFinder.UI.DetailPage(UIParent, {})
local calls = {}
register({ Inset = function(f) calls.inset = f end, Panel = function(f, o) calls.panel = { f, o } end, Button = function() end })
eq(calls.inset, inset, "EUI strips the inset"); eq(calls.panel[1], inset); eq(calls.panel[2].inset, true, "and paints an inset panel")
_G.EllesmereUI = nil
for k, v in pairs(saved) do _G[k] = v end
env.Restore()
