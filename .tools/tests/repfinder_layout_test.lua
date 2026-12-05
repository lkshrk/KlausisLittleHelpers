local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Features/RepFinder/Route.lua")
for _, f in ipairs({ "Style", "Crest", "TopFrame", "FactionCard", "Overview", "ChainList", "QuestRow", "ZoneHeader", "QuestList",
    "DetailPage", "RewardsPage", "FactionPage" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
local function anchor(frame, point)
    for _, pt in ipairs(frame.points) do
        if pt[1] == point then return pt end
    end
end
local function Same(a, b, point, msg)
    local pa, pb = anchor(a, point), anchor(b, point)
    eq(pa[4], pb[4], msg .. " x"); eq(pa[5], pb[5], msg .. " y")
end

local R = ns.RepFinder
ns.GetSettings = function() return { collapsed = {} } end
local steps, homes = {}, 0
local handlers = { onStep = function(d) steps[#steps + 1] = d end, onHome = function() homes = homes + 1 end }
local roles = {}
local originalText = ns.UI.Style.Text
ns.UI.Style.Text = function(parent, role, layer) local fs = originalText(parent, role, layer); roles[fs] = role; return fs end
local scrolls, realScroll = {}, ns.UI.ScrollArea
ns.UI.ScrollArea = function(...)
    local area = realScroll(...)
    scrolls[area] = true
    return area
end
local overview = R.UI.Overview(UIParent, handlers)
local page = R.UI.FactionPage(UIParent, handlers)
ns.UI.ScrollArea = realScroll
ok(scrolls[overview.grid], "overview owns the shared scroll area it constructed")
local fm = { faction = { id = 576, name = "Timbermaw Hold", home = "Felwood", icon = "i" },
    standing = { label = "Neutral", reaction = 4, cur = 0, max = 3000 }, recs = {}, total = 1, done = 0, available = 0, open = 0,
    groups = { zones = {}, repeatable = {}, later = {} } }
overview:Update({ factions = { fm }, byId = { [576] = fm }, available = 0 }, {})
page:Update(fm, {})

eq(roles[page.name], "title", "faction name uses title role")
eq(roles[page.homeLine], "caption", "home line uses caption role")
eq(roles[page.heading], "section-title", "quest heading uses section title role")
eq(roles[page.count], "body", "quest count uses body role")
local card = overview.cards[1]
eq(roles[card.count], "body", "card count uses body role")
eq(roles[card.meta], "muted", "card metadata uses muted role")
card:Update(fm, false); eq(roles[card.count], "body", "card reuse retains count role")
local expectedBody = ns.UI.Style.Text(UIParent, "body")
local expectedTitle = ns.UI.Style.Text(UIParent, "title")
for i = 1, 4 do
    eq(card.count.textColor[i], expectedBody.textColor[i], "reused card retains body color")
    eq(page.name.textColor[i], expectedTitle.textColor[i], "updated faction name retains title color")
end
for i = 1, 3 do
    eq(card.count.font[i], expectedBody.font[i], "reused card retains body font")
    eq(page.name.font[i], expectedTitle.font[i], "updated faction name retains title font")
end
eq(card.count.text, "0 / 3,000", "card reuse retains standing count")
local Lay = R.UI.Layout
for _, v in ipairs({ overview, page }) do
    eq(anchor(v.nav, "TOPLEFT")[4], Lay.PAD); eq(anchor(v.nav, "TOPLEFT")[5], -Lay.NAV_TOP, "nav row at the top")
    eq(anchor(v.header, "TOPLEFT")[5], -Lay.HEAD_TOP); eq(v.header.height, Lay.HEAD_HEIGHT)
    eq(anchor(v.divider, "TOPLEFT")[5], -Lay.DIVIDER_Y); eq(v.divider.width, 733)
end
eq(Lay.NAV_TOP, 8); eq(Lay.HEAD_TOP, Lay.NAV_TOP + 26 + 4, "header 4 below the nav row"); eq(Lay.HEAD_HEIGHT, 64)
eq(Lay.DIVIDER_Y, Lay.HEAD_TOP + Lay.HEAD_HEIGHT, "divider right under the header"); eq(Lay.CONTENT_TOP, Lay.DIVIDER_Y + 16 + 4, "content 4 below the divider")
ok(Lay.HEAD_TOP >= Lay.NAV_TOP + 26, "header below the nav row")
ok(Lay.DIVIDER_Y >= Lay.HEAD_TOP + Lay.HEAD_HEIGHT, "divider below the header")
ok(Lay.CONTENT_TOP >= Lay.DIVIDER_Y + 16, "content below the divider")
Same(overview.nav, page.nav, "TOPLEFT", "nav row")
Same(overview.prev, page.prev, "LEFT", "prev arrow"); Same(overview.home, page.home, "LEFT", "Factions button")
Same(overview.next, page.next, "LEFT", "next arrow")
eq(overview.home.width, page.home.width); eq(overview.home.text, "Factions")
Same(overview.header, page.header, "TOPLEFT", "header"); Same(overview.header, page.header, "TOPRIGHT", "header right")
eq(overview.header.height, page.header.height, "same header height")
Same(overview.divider, page.divider, "TOPLEFT", "divider")
eq(anchor(overview.grid, "TOPLEFT")[5], -Lay.CONTENT_TOP, "overview content top")
eq(anchor(page.left, "TOPLEFT")[5], -Lay.CONTENT_TOP, "quest list top"); eq(anchor(page.detail, "TOPLEFT")[5], -Lay.CONTENT_TOP, "detail top")

eq(overview.home.pressed, true, "Factions is the current page on the overview")
eq(page.home.pressed, false, "and not on a faction page")
eq(overview.headline:GetParent(), overview.header, "the summary sits in the header slot")
eq(overview.hide:GetParent(), overview.header, "Hide completed sits in the header slot")
eq(page.crest:GetParent(), page.header)
env.Fire(overview.next, "OnClick"); env.Fire(overview.prev, "OnClick")
eq(steps[1], 1, "next from the overview"); eq(steps[2], -1, "prev from the overview")
env.Fire(overview.home, "OnClick"); eq(homes, 1)
env.Restore()

eq(roles[overview.title], "title", "overview title uses the faction page title role")
eq(overview.title.text, "Factions", "overview title names the view")
eq(anchor(overview.title, "TOPLEFT")[5], anchor(page.name, "TOPLEFT")[5], "overview and faction titles share a baseline")
eq(roles[overview.headline], "caption", "overview summary uses the caption role like the home line")
eq(overview.headline.text, "No quests available now", "overview summary is one plain line")
local groupHeader = overview.headers[1]
eq(roles[groupHeader.label], "section-title", "group headers match the quest list heading")
eq(roles[groupHeader.count], "body", "group counts match the quest list count")
eq(groupHeader.divider, nil, "group headers draw no second divider")
eq(anchor(groupHeader.label, "TOPLEFT")[4], 0, "group labels align with the cards")
local gridX = anchor(overview.grid, "TOPLEFT")[4]
local cardsCenter = gridX + (overview.cards[1].width * 2 + 4) / 2
local dividerCenter = anchor(overview.divider, "TOPLEFT")[4] + overview.divider.width / 2
ok(math.abs(cardsCenter - dividerCenter) <= 0.5, "the card gap lines up with the divider ornament")
ok(math.abs(cardsCenter - 400) <= 0.5, "the cards are centred in the window")
eq(Lay.PAD + anchor(overview.title, "TOPLEFT")[4], gridX, "the Factions title lines up with the cards")
