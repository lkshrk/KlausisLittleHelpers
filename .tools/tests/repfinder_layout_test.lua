local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "FilterButton", "SearchBox", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "IconButton", "ScrollArea", "Section", "RequirementLine" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
addon("Core/Waypoints.lua"); addon("Core/Guidance/TomTom.lua"); addon("Features/RepFinder/Map.lua"); addon("Features/RepFinder/Vendors.lua"); addon("Features/RepFinder/RewardItems.lua"); addon("Features/RepFinder/MapMarks.lua"); setfenv(assert(loadfile(".tools/tests/repfinder_givers_load.lua")), getfenv(1))()
for _, f in ipairs({ "Style", "Crest", "TopFrame", "FactionRow", "SearchBox", "FilterButton", "PageActions", "WritLink", "Overview", "QuestRow", "StepRow", "QuestList",
    "ItemEntry", "DetailBody", "DetailMapButton", "DetailPage", "VendorLine", "RewardsPage", "FactionPage" }) do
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
ns.UI.Style.Text = function(parent, role, color, layer) local fs = originalText(parent, role, color, layer); roles[fs] = color and (role .. " " .. color) or role; return fs end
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
eq(roles[page.homeLine], "small", "home line uses the small role")
eq(page.heading, nil, "no quest heading")
eq(roles[page.count], "small", "quest count is small white")
local row = overview.rows[1]
local nameColor = { unpack(row.name.textColor) }
row:Update(fm, false)
local expectedTitle = ns.UI.Style.Text(UIParent, "title")
for i = 1, 4 do
    eq(row.name.textColor[i], nameColor[i], "reused row retains its name color")
    eq(page.name.textColor[i], expectedTitle.textColor[i], "updated faction name retains title color")
end
for i = 1, 3 do eq(page.name.font[i], expectedTitle.font[i], "updated faction name retains title font") end
eq(row.state, "locked", "row reuse retains its status"); eq(row.statusIcon.iconName, "lockQuest")
local Lay = R.UI.Layout
eq(Lay.BOTTOM, 10); eq(Lay.LABEL_X, 10); eq(Lay.HEADER_H, 26); eq(Lay.TILE_PAD, 14); eq(Lay.HEAD_GAP, 16)
eq(Lay.SECTION_GAP, 14); eq(Lay.COLUMN_GAP, 16); eq(Lay.STATUS_ICON, 14); eq(Lay.SMALL_ICON, 12)
for _, v in ipairs({ overview, page }) do
    eq(anchor(v.nav, "TOPLEFT")[4], Lay.PAD); eq(anchor(v.nav, "TOPLEFT")[5], -Lay.NAV_TOP, "nav row at the top")
    eq(anchor(v.header, "TOPLEFT")[5], -Lay.HEAD_TOP); eq(v.header.height, Lay.HEAD_HEIGHT)
    local mid = anchor(v.divider, "LEFT"); eq(mid[2], v); eq(mid[3], "TOPLEFT"); eq(mid[4], Lay.PAD, "the flat divider starts at the content edge")
    eq(mid[5], -(Lay.DIVIDER_Y + 8), "divider centred in its 16 px slot")
    local dr = anchor(v.divider, "RIGHT"); eq(dr[3], "TOPRIGHT"); eq(dr[4], -Lay.PAD, "and ends at the other content edge"); eq(dr[5], mid[5])
end
eq(Lay.NAV_TOP, 8); eq(Lay.NAV_SIZE, 22, "one control height in the nav row"); eq(Lay.HEAD_TOP, 38, "the header keeps its place")
ok(Lay.HEAD_TOP >= Lay.NAV_TOP + Lay.NAV_SIZE + 4, "header below the nav row"); eq(Lay.HEAD_HEIGHT, 64)
for _, v in ipairs({ overview, page }) do
    eq(v.prev.height, 22); eq(v.next.height, 22); eq(v.home.height, 22, "arrows and Factions share one height")
    eq(v.prev.width, 22); eq(v.nav.height, 22); eq(v.nav.width, 22 * 2 + 86 + 4 * 2, "the nav row fits its buttons")
end
eq(overview.filter.height, 22); eq(overview.search.height, 22)
eq(Lay.DIVIDER_Y, Lay.HEAD_TOP + Lay.HEAD_HEIGHT, "divider right under the header"); eq(Lay.CONTENT_TOP, Lay.DIVIDER_Y + 16 + 4, "content 4 below the divider")
ok(Lay.DIVIDER_Y >= Lay.HEAD_TOP + Lay.HEAD_HEIGHT, "divider below the header")
ok(Lay.CONTENT_TOP >= Lay.DIVIDER_Y + 16, "content below the divider")
Same(overview.nav, page.nav, "TOPLEFT", "nav row")
Same(overview.prev, page.prev, "LEFT", "prev arrow"); Same(overview.home, page.home, "LEFT", "Factions button")
Same(overview.next, page.next, "LEFT", "next arrow")
eq(overview.home.width, page.home.width); eq(overview.home.text, "Factions")
Same(overview.header, page.header, "TOPLEFT", "header"); Same(overview.header, page.header, "TOPRIGHT", "header right")
eq(overview.header.height, page.header.height, "same header height")
Same(overview.divider, page.divider, "LEFT", "divider")
eq(anchor(overview.grid, "TOPLEFT")[5], -Lay.CONTENT_TOP, "overview content top")
eq(anchor(page.left, "TOPLEFT")[5], -Lay.CONTENT_TOP, "quest list top"); eq(anchor(page.detail, "TOPLEFT")[5], -Lay.CONTENT_TOP, "detail top")

eq(overview.home.pressed, true, "Factions is the current page on the overview")
eq(page.home.pressed, false, "and not on a faction page")
eq(overview.headline:GetParent(), overview.header, "the summary sits in the header slot")
eq(overview.filter:GetParent(), overview.nav, "the filter sits in the nav row")
eq(page.crest:GetParent(), page.header)
env.Fire(overview.next, "OnClick"); env.Fire(overview.prev, "OnClick")
eq(steps[1], 1, "next from the overview"); eq(steps[2], -1, "prev from the overview")
env.Fire(overview.home, "OnClick"); eq(homes, 1)
env.Restore()

eq(roles[overview.title], "title", "overview title uses the faction page title role")
eq(overview.title.text, "Factions", "overview title names the view")
eq(anchor(overview.title, "TOPLEFT")[5], anchor(page.name, "TOPLEFT")[5], "overview and faction titles share a baseline")
eq(roles[overview.headline], "small", "overview summary uses the small role like the home line")
eq(overview.headline.text, "No quests to pick up now", "overview summary is one plain line")
eq(roles[overview.shelfHeader.label], "body gold", "the shelf header matches the kind headers")
eq(roles[overview.shelfHeader.count], "body grey", "its count is grey like the kind header counts")
eq(anchor(overview.shelfHeader.label, "LEFT")[4], 10, "shelf label at x 10 like the kind headers")
eq(overview.shelfHeader.height, 26, "shelf header as tall as the kind headers")
local gridX = anchor(overview.grid, "TOPLEFT")[4]
local rowsCenter = gridX + (overview.rows[1].width * 2 + 4) / 2
ok(math.abs(Lay.DIVIDER_X + Lay.DIVIDER_W / 2 - 400) <= 0.5, "the ornament is centred on the rows too")
ok(math.abs(rowsCenter - 400) <= 0.5, "the rows are centred in the window")
eq(gridX, Lay.PAD, "one content edge: the grid starts at PAD"); eq(overview.rows[1].width, 384, "two 384 px columns fill PAD..800-PAD")
eq(anchor(overview.grid, "BOTTOMRIGHT")[4], -(Lay.PAD - overview.grid.gutter), "the content ends at 800-PAD; the scroll thumb sits in the margin")
eq(anchor(overview.title, "TOPLEFT")[4], 0, "the Factions title at the header's left edge, like the crest")
eq(Lay.GROUP_GAP, 10); eq(Lay.ROW_GAP, 4)
eq(overview.hide.width, 22, "the Hide completed toggle")
eq(anchor(overview.hide, "TOPRIGHT")[2], overview); eq(anchor(overview.hide, "TOPRIGHT")[4], -Lay.PAD, "the toggle on the 786 content edge")
eq(anchor(overview.filter, "RIGHT")[2], overview.hide, "the filter left of the toggle"); eq(anchor(overview.filter, "RIGHT")[4], -Lay.NAV_GAP, "nav gap")
eq(anchor(overview.search, "RIGHT")[2], overview.filter, "the search box left of the filter"); eq(anchor(overview.search, "RIGHT")[4], -Lay.NAV_GAP, "nav gap")
eq(anchor(overview.headline, "RIGHT")[2], overview.header, "the summary stays in the header")
