local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "FilterButton", "SearchBox", "ZoneHeader", "HideToggle", "EmptyState", "MarkButton", "Menu", "IconButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/Reputation.lua"); addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
for _, f in ipairs({ "Style", "TopFrame", "FactionRow", "SearchBox", "FilterButton", "Overview", "QuestRow", "StepRow" }) do
    addon("Features/RepFinder/UI/" .. f .. ".lua")
end
local saved = { FACTION_BAR_COLORS = rawget(_G, "FACTION_BAR_COLORS"), NORMAL_FONT_COLOR = rawget(_G, "NORMAL_FONT_COLOR") }
_G.FACTION_BAR_COLORS = { [4] = { r = 0.9, g = 0.7, b = 0 }, [5] = { r = 0, g = 0.6, b = 0.1 }, [8] = { r = 0, g = 0.6, b = 0.1 } }
_G.NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
local function near(a, b, msg) ok(math.abs(a - b) < 1e-3, (msg or "") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function Y(f) return f.points[1][5] end
local function X(f) return f.points[1][4] end
local function Anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end

local function FM(id, name, group, extra)
    local fm = { faction = { id = id, name = name, group = group, icon = "Interface\\Icons\\INV_Misc_Book_11" },
        standing = { label = "Neutral", reaction = 4, cur = 750, max = 3000 }, total = 9, done = 1, available = 0, open = 0,
        repNow = 0, discovered = true }
    for k, v in pairs(extra or {}) do fm[k] = v end
    return fm
end

local calls = { open = {}, star = {}, filter = {}, search = {}, kind = {} }
local view = ns.RepFinder.UI.Overview(UIParent, {
    onOpen = function(id) calls.open[#calls.open + 1] = id end,
    onStar = function(id) calls.star[#calls.star + 1] = id end,
    onFilter = function(v) calls.filter[#calls.filter + 1] = v end,
    onSearch = function(t) calls.search[#calls.search + 1] = t end,
    onKindToggle = function(k) calls.kind[#calls.kind + 1] = k end,
    onHideFinished = function() calls.hide = (calls.hide or 0) + 1 end,
})

local tm = FM(576, "Timbermaw Hold", "classic", { available = 2, repNow = 1250 })
local ad = FM(529, "Argent Dawn", "classic", { available = 1, repNow = 300 })
local cc = FM(609, "Cenarion Circle", "classic")
local zt = FM(270, "Zandalar Tribe", "classic", { exalted = true, standing = { label = "Exalted", reaction = 8, cur = 1, max = 1, capped = true } })
local hw = FM(749, "Hydraxian Waterlords", "classic")
hw.faction.noQuests = true
local gh = FM(2765, "Guardians of Hyjal", "forever", { upcoming = "A future event." })
local wa = FM(2819, "The Watchers", "forever", { questsUnavailable = "Quest data unavailable" })
local model = { factions = { tm, ad, cc, zt, hw, gh, wa }, byId = {}, available = 3 }
local function Show(m, settings, opts)
    view:Update(m or model, settings or {}, opts or { favourites = {}, filter = "all", collapsed = {} })
end

Show()
eq(view.headline.text, "3 quests to pick up now", "summary line stays")
model.available, model.repeatableNow = 0, 2; Show()
eq(view.headline.text, "Only repeatable quests to pick up now", "only repeatables: the row tooltip's words, no period like every summary state")
model.repeatableNow = 0; Show()
eq(view.headline.text, "No quests to pick up now")
model.available, model.repeatableNow = 3, 2; Show()
eq(view.headline.text, "3 quests to pick up now", "one-time quests keep the count")
eq(view.shelfHeader.shown, true, "the shelf header is always shown"); eq(view.shelfHeader.label.text, "Favourites")
eq(view.hint.shown, true); eq(view.hint.text, "Star a faction to keep it here.")
eq(#view.headers, 2, "one header per non-empty kind")
eq(view.headers[1].label.text, "Forever"); eq(view.headers[1].count.text, "2")
eq(view.headers[2].label.text, "Classic"); eq(view.headers[2].count.text, "5")
Show(model, {}, { favourites = {}, filter = "quests", collapsed = {} })
eq(view.headers[1].label.text, "Forever"); eq(view.headers[1].count.text, "0/2", "a group the filter empties stays")
eq(view.headers[2].label.text, "Classic"); eq(view.headers[2].count.text, "2/5", "a filtered group shows shown/total")
Show()
eq(view.headers[2].count.text, "5", "an unfiltered group shows its plain count")
local rows = view.rows
eq(#rows, 7)
eq(rows[1].fm.faction.id, 2765); eq(rows[3].fm, tm, "rep now first in the group")
eq(view.headers[1].width, X(rows[2]) + rows[2].width, "headers span both columns")
ok(X(rows[2]) >= X(rows[1]) + rows[1].width, "the second column right of the first"); eq(Y(rows[1]), Y(rows[2]), "two per line")
eq(X(rows[3]), X(rows[1])); eq(X(rows[4]), X(rows[2])); ok(Y(rows[3]) - Y(rows[5]) > rows[3].height, "lines step down past a row")
eq(X(rows[5]), X(rows[1])); eq(X(rows[7]), X(rows[1]), "left to right, then down")
eq(Y(view.shelfHeader), 0)
ok(Y(view.headers[1]) < Y(view.hint) - view.hint.height, "the first group below the hint")
ok(Y(rows[1]) <= Y(view.headers[1]) - view.headers[1].height, "rows below their header")
ok(Y(view.headers[2]) < Y(rows[1]) - rows[1].height, "the next group below the last line")
eq(X(view.hint), view.headers[1].label.points[1][4], "the hint lines up with the header labels")
local shelf = view.shelfHeader
eq(shelf.height, view.headers[1].height, "the shelf header is as tall as the kind headers"); eq(shelf.width, view.headers[1].width)
eq(shelf.enabled, false, "the shelf header is locked"); eq(shelf.fold.shown, false, "and has no fold arrow")
eq(shelf.label.points[1][4], view.headers[1].label.points[1][4], "its label lines up with the kind headers")
env.Fire(shelf, "OnClick"); eq(#calls.kind, 0, "a shelf header click does nothing")
eq(view.grid.contentHeight, -Y(rows[7]) + rows[7].height)
ok(Anchor(view.grid, "BOTTOMRIGHT")[5] > 0, "the list keeps a bottom margin above the window edge")
eq(view.headline.maxLines, 2, "the summary may wrap to two lines"); ok(view.headline.wordWrap ~= false)
local room = ns.RepFinder.UI.Layout.WIDTH - 2 * ns.RepFinder.UI.Layout.PAD - 4 - view.filter:GetWidth() - 8 - 22 - 8 - view.search.width - 12 - Anchor(view.title, "TOPLEFT")[4]
local longest = "Rep Finder: Questie has no reputation quests for these factions. Update Questie or KLH."
ok(#longest * 5 <= room * 2, "the longest notice fits in two summary lines")
ok(10 + 22 + 4 + 2 * 12 <= ns.RepFinder.UI.Layout.HEAD_HEIGHT, "two summary lines stay in the header")
eq(Anchor(view.filter, "RIGHT")[2], view.hide, "the toggle right of the filter")
eq(Anchor(view.search, "RIGHT")[2], view.filter, "the search box left of the filter")
ok(view.filter:GetWidth() >= ns.RepFinder.UI.Layout.BAR_WIDTH, "the filter is at least one bar width")
eq(view.search.width, view.filter:GetWidth(), "the search box matches the filter button")
local filterWidth = view.filter:GetWidth()
view.filter:SetWidth(filterWidth + 30); view.filter:GetScript("OnSizeChanged")(view.filter)
eq(view.search.width, filterWidth + 30, "a wider filter widens the search box")
view.filter:SetWidth(filterWidth); view.filter:GetScript("OnSizeChanged")(view.filter)

local trow = rows[3]
env.Fire(trow, "OnClick"); eq(calls.open[1], 576, "a row click reaches onOpen")
env.Fire(trow.star, "OnClick"); eq(calls.star[1], 576, "a star click reaches onStar")

Show(model, {}, { favourites = { 270, 576 }, filter = "all", collapsed = {} })
eq(view.hint.shown, false, "no hint with favourites"); eq(view.shelfHeader.count.text, "2")
eq(view.rows[1].fm, zt, "shelf first, in star order"); eq(view.rows[2].fm, tm)
eq(X(view.rows[2]), X(rows[2])); ok(Y(view.rows[1]) < Y(view.shelfHeader) - view.shelfHeader.height, "shelf rows below the shelf header")
eq(view.rows[1].starred, true); eq(view.headers[2].count.text, "3", "a starred faction is not repeated in its group")
for i = 3, #view.rows do ok(view.rows[i].fm ~= tm and view.rows[i].fm ~= zt, "starred only on the shelf") end

local recycled = view.rows[1]
Show()
eq(view.rows[1], recycled, "rows are pooled"); eq(recycled.fm, gh); eq(recycled.starred, false, "a pooled row is refilled")
Show({ factions = { cc }, byId = {}, available = 0 })
eq(view.rows[1], recycled); eq(recycled.fm, cc)

Show(model, {}, { favourites = {}, filter = "all", collapsed = { classic = true } })
eq(#view.headers, 2, "a collapsed group keeps its header"); eq(view.headers[2].collapsed, true)
eq(#view.rows, 2, "and shows no rows"); eq(view.headers[1].collapsed, false)
env.Fire(view.headers[2], "OnClick"); eq(calls.kind[1], "classic", "the header toggles its kind")

Show(model, {}, { favourites = { 576 }, filter = "all", collapsed = { classic = true }, search = "ar" })
eq(view.headers[1].label.text, "Forever"); eq(view.headers[2].collapsed, false, "search expands matching groups")
eq(view.hint.shown, false, "no hint while searching")
local names = {}
for i, r in ipairs(view.rows) do names[i] = r.fm.faction.id end
eq(table.concat(names, ","), "2765,529,609,270", "search narrows across groups")
eq(view.headers[2].enabled, false, "headers are locked while searching"); eq(view.headers[2].fold.shown, false, "without the expand arrow")
local kindCalls = #calls.kind
env.Fire(view.headers[2], "OnClick"); eq(#calls.kind, kindCalls, "a header click during search keeps the stored collapse")
Show(model, {}, { favourites = { 576 }, filter = "all", collapsed = {}, search = "zzz" })
eq(view.noMatch.shown, true); eq(view.noMatch.text, "No faction matches zzz."); eq(#view.rows, 0); eq(#view.headers, 0)
eq(view.shelfHeader.shown, false, "only the message with no match")
eq(view.noMatch.justifyH, "LEFT", "one-line empties are left-aligned"); ok(view.noMatch.textColor[1] < 1, "in grey like the shelf hint")
eq(view.noMatch:GetParent(), view.grid.content); eq(X(view.noMatch), X(view.hint), "at the hint's x")
Show()
eq(view.noMatch.shown, false)
eq(view.headers[2].enabled, true, "headers unlock after the search"); eq(view.headers[2].fold.shown, true)
local spent = { factions = { zt, cc }, byId = {}, available = 0 }
Show(spent, { hideFinished = true }, { favourites = { 609 }, filter = "all", collapsed = {}, hideCompleted = true })
eq(#view.headers, 1, "a group the filter empties keeps its header"); eq(view.headers[1].count.text, "0/1")
eq(view.noMatch.shown, false, "the 0/n count says it, no message")
eq(view.shelfHeader.shown, true); eq(#view.rows, 1, "the shelf stays")
Show(spent, {}, { favourites = { 609, 270 }, filter = "quests", collapsed = {} })
eq(#view.headers, 0, "no group when every faction is on the shelf"); eq(view.noMatch.shown, false)

local box = view.search.box
box:SetText("tim"); env.Fire(box, "OnTextChanged", true); eq(calls.search[1], "tim", "typing reaches onSearch")
Show(model, {}, { favourites = {}, filter = "all", collapsed = {}, search = "Arg" })
eq(box.text, "Arg", "the box follows the view's search")
Show()
eq(box.text, "", "and clears with it")

local menus = {}
local realDropdown = ns.UI.DropdownMenu
ns.UI.DropdownMenu = function(anchor, items) menus[#menus + 1] = { anchor = anchor, items = items } end
Show(model, {}, { favourites = {}, filter = "discovered", collapsed = {} })
eq(view.filter.text, "Show: Discovered", "the button follows the view's filter")
eq(view.hide.on, false); eq(view.hide.pressed, nil, "the eye carries the state, not pressed")
env.Fire(view.filter, "OnClick")
menus[1].items[3].onClick(); eq(calls.filter[1], "quests", "a filter entry reaches onFilter")
eq(#menus[1].items, 3)
env.Fire(view.hide, "OnClick"); eq(calls.hide, 1, "the toggle reaches onHideFinished")
Show(model, { hideFinished = true }, { favourites = {}, filter = "discovered", collapsed = {}, hideCompleted = true })
eq(view.hide.on, true, "the toggle follows the Hide completed setting")
ns.UI.DropdownMenu = realDropdown

eq(view.search:GetParent(), view.nav); eq(view.filter:GetParent(), view.nav)
view:Update({ loading = true }, {}, {}); eq(view.message.text, "Loading quests from Questie..."); eq(view.headline.shown, false)
eq(view.filter.shown, false); eq(view.hide.shown, false); eq(view.search.shown, false); eq(#view.rows, 0); eq(view.shelfHeader.shown, false, "the message replaces the list")
eq(view.hint.shown, false); eq(view.noMatch.shown, false)
view:Update({ notice = "Questie is not loaded." }, {}, {})
eq(view.message.text, "Questie is not loaded."); eq(view.message.shown, true)
local any = false
for _, r in ipairs({ recycled, trow }) do if r.shown then any = true end end
eq(any, false, "no rows with a notice")

for _, a in ipairs({ "options_listexpand_left", "_options_listexpand_middle", "options_listexpand_right", "options_listexpand_right_expanded" }) do
    env.atlases[a] = {}
end
local plainDivider = ns.RepFinder.UI.Style.Divider(UIParent)
local pl = ns.UI.Palette.line
eq(plainDivider.height, 1, "without the ornament a 1 px rule"); near(plainDivider.colorTexture[1], pl[1], "in the palette line like every rule")
near(plainDivider.colorTexture[4], 1, "at full alpha")
env.atlases["ui-journeys-renown-divider"] = {}
local journal = ns.RepFinder.UI.Overview(UIParent, {})
eq(journal.divider.atlas, "ui-journeys-renown-divider", "the Blizzard look keeps the ornament")
eq(journal.divider.height, ns.RepFinder.UI.Layout.DIVIDER_H, "in its divider slot"); eq(journal.divider.width, ns.RepFinder.UI.Layout.DIVIDER_W, "the ornament keeps its 733")
eq(Anchor(journal.divider, "LEFT")[4], ns.RepFinder.UI.Layout.DIVIDER_X, "centred at its own x"); eq(Anchor(journal.divider, "RIGHT"), nil)
journal:Update(model, {}, { favourites = {}, filter = "all", collapsed = {}, search = "ar" })
eq(journal.headers[1].blizzard, true); eq(journal.headers[1].right.atlas, "_options_listexpand_middle", "no expand arrow while searching")
eq(journal.shelfHeader.blizzard, true); eq(journal.shelfHeader.right.atlas, "_options_listexpand_middle", "the shelf uses the locked band")
journal:Update(model, {}, { favourites = {}, filter = "all", collapsed = {} })
eq(journal.headers[1].right.atlas, "options_listexpand_right_expanded", "the arrow returns after the search")

local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/Skin.lua")
local earlyView = ns.RepFinder.UI.Overview(UIParent, {})
eq(earlyView.divider.atlas, "ui-journeys-renown-divider")
register({ Panel = function() end, EditBox = function() end, Button = function() end, ApplyBarFill = function() end,
    GetAccentColor = function() return 0.2, 0.4, 0.8 end, GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end })
local d = earlyView.divider
eq(d.height, 1, "the ornament goes flat once EUI registers"); eq(d.atlas, nil); eq(Anchor(d, "RIGHT")[4], -ns.RepFinder.UI.Layout.PAD, "spanning the content edges")
near(d.colorTexture[3], 0.8, "in the accent"); near(d.colorTexture[4], ns.UI.RULE_ALPHA, "as strong as the header rules")
local lateDivider = ns.RepFinder.UI.Style.Divider(UIParent)
eq(lateDivider.height, 1, "a divider made in EUI is flat"); near(lateDivider.colorTexture[1], 0.2)
_G.EllesmereUI = nil

for k, v in pairs(saved) do _G[k] = v end
env.Restore()
