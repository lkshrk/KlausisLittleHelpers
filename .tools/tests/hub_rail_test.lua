local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua")
for _, f in ipairs({ "Palette", "Textures", "Style" }) do addon("Core/UI/" .. f .. ".lua") end
local looks = {}
ns.UI.OnLooksChanged = function(fn) looks[#looks + 1] = fn end
addon("Core/Hub/Contract.lua"); addon("Core/Hub/Hub.lua"); addon("Core/Hub/Rail.lua")
local UI = ns.UI
local L = UI.Layout

local parent = CreateFrame("Frame", nil, UIParent)
parent:SetSize(150, 470)
local selected, running = {}, {}
local rail = ns.Hub.UI.Rail(parent, {
    onSelect = function(id) selected[#selected + 1] = id end,
    onRunning = function(entry) running[#running + 1] = entry end,
})

local function Sec(id, group, title, icon) return { id = id, group = group, title = title, icon = icon } end
local sections = { Sec("today", "start", "Today", "hubFeatures"), Sec("reputation", "quests", "Reputation", "hubReputation"), Sec("books", "quests", "Books") }
rail:Update(sections, "reputation", { reputation = { text = "31/40" } }, {})

local function Size(fs) return select(2, fs:GetFont()) end
local function Grey(fs)
    local r, g, b = UI.Style.Color("grey")
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function White(fs)
    local r, g, b = UI.Style.Color("white")
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function At(frame, i)
    local _, _, _, x, y = frame:GetPoint(i or 1)
    return x, y
end
local function Shown(list)
    local out = {}
    for _, f in ipairs(list) do if f:IsShown() then out[#out + 1] = f end end
    return out
end

local labels = Shown(rail.labels)
eq(#labels, 0, "no group headings")
local lines = Shown(rail.lines)
eq(#lines, 3, "one line per section")
local firstY = select(2, At(lines[1]))
eq(firstY, -L.PAD, "first tab at PAD")
eq(select(2, At(lines[2])), firstY - L.HEADER_H)
eq(select(2, At(lines[3])), firstY - 2 * L.HEADER_H)

for _, line in ipairs(lines) do
    eq(line.kind, "Button"); eq(line:GetWidth(), 149); eq(line:GetHeight(), L.HEADER_H)
    eq(Size(line.title), 12, "title is body"); ok(White(line.title), "title is white"); eq((At(line.title)), 32, "titles start at x 32")
end
eq(lines[1].title.text, "Today"); eq(lines[2].title.text, "Reputation")
eq(lines[2].count.text, "31/40"); eq(lines[2].count:IsShown(), true)
eq(Size(lines[2].count), 10, "count is small"); ok(Grey(lines[2].count), "count is grey")
eq(lines[2].count.justifyH, "RIGHT")
eq((At(lines[2].count)), -L.LABEL_X, "count LABEL_X from the line edge")
eq(lines[1].count:IsShown(), false, "no count for a nil count")
eq(lines[2].title:GetWidth(), 149 - 32 - L.LABEL_X - UI.TextWidth(lines[2].count) - L.ROW_GAP, "title and count share the line exactly")
eq(lines[1].title:GetWidth(), 149 - 32 - 10, "a title without a count takes the room up to the edge")

eq(lines[1].icon.file, ns.UI.Textures.Resolve("hubFeatures").file); eq(lines[1].icon.width, 16); eq(lines[1].icon:IsShown(), true)
eq(lines[1].icon.iconName, "hubFeatures")
local ip = lines[1].icon.points[1]; eq(ip[1], "CENTER"); eq(ip[3], "LEFT"); eq(ip[4], 18); eq(ip[5], 0)
eq(lines[3].icon:IsShown(), false, "no icon name, no icon"); eq((At(lines[3].title)), 32, "the title keeps x 32")
eq(lines[2].bar:IsShown(), true); eq(lines[2].bar:GetWidth(), 2)
do
    local pts = lines[2].bar.points
    eq(#pts, 2, "the bar is anchored top and bottom")
    eq(pts[1][1], "TOPLEFT"); eq(pts[2][1], "BOTTOMLEFT"); eq(pts[1][4], 0); eq(pts[2][4], 0); eq(pts[1][5], 0); eq(pts[2][5], 0)
    eq(pts[1][2], lines[2]); eq(pts[2][2], lines[2])
end
local bc0 = lines[2].bar.colorTexture; local ar0, ag0, ab0 = UI.Accent(); ok(bc0[1] == ar0 and bc0[2] == ag0 and bc0[3] == ab0 and bc0[4] == 1)
eq(lines[1].bar:IsShown(), false); eq(lines[3].bar:IsShown(), false)
rail:Update(sections, "books", {}, {})
local shownBars = 0
for _, l in ipairs(Shown(rail.lines)) do if l.bar:IsShown() then shownBars = shownBars + 1 end end
eq(shownBars, 1, "one selection after the current section moved"); ok(Shown(rail.lines)[3].bar:IsShown())
local saved = UI.Accent
UI.Accent = function() return 0.2, 0.4, 0.6 end
for _, fn in ipairs(looks) do fn() end
eq(Shown(rail.lines)[3].bar.colorTexture[1], 0.2, "the bar repaints on a looks change")
eq(Shown(rail.lines)[1].bar:IsShown(), false, "a looks change keeps a hidden bar hidden")
UI.Accent = saved
rail:Update({ Sec("ghost", "start", "Ghost", "noSuchIcon") }, "ghost", {}, {})
eq(Shown(rail.lines)[1].icon:IsShown(), false, "an unresolved icon draws nothing"); eq((At(Shown(rail.lines)[1].title)), 32)
rail:Update({ Sec("today", "start", "Today") }, "today", {}, {}); eq(Shown(rail.lines)[1].icon:IsShown(), false, "a reused line drops its old icon")
for _, n in ipairs({ "hubFeatures", "hubRoute", "hubReputation", "hubBooks", "hubWrits" }) do ok(ns.UI.Textures.Resolve(n), n .. " resolves") end
do
    local w, h = ns.UI.Textures.DrawDims("hubBooks", 16)
    ok(h <= 16 and w <= 36, "the book atlas is drawn through DrawDims")
    local T = ns.UI.Textures
    local spec = { atlas = T.NAMES.loreBook.atlas }
    env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
    local function Icon(id, name) rail:Update({ Sec(id, "start", id, name) }, id, {}, {}); return Shown(rail.lines)[1].icon end
    local icon = Icon("a", "hubFeatures")
    local file = icon.file
    ok(file and not icon.atlas, "a file icon first")
    icon = Icon("b", "loreBook")
    eq(icon.atlas, spec.atlas, "the atlas draws when the client has it"); eq(icon.file, nil)
    local aw, ah = T.DrawDims("loreBook", 16)
    eq(icon.width, aw); eq(icon.height, ah); ok(icon.height <= 31 and icon.width <= 36, "never above native")
    icon = Icon("c", "hubFeatures")
    eq(icon.file, file); eq(icon.atlas, nil, "atlas state does not stay on the file icon"); eq(icon.width, 16)
    env.atlases[spec.atlas] = nil
end
rail:Update(sections, "reputation", { reputation = "31/40" }, {})
lines = Shown(rail.lines)

local function Wash(line) return line.hl end
local function Is(tex, r, g, b, a)
    local c = tex.colorTexture
    return tex:IsShown() and c and c[1] == r and c[2] == g and c[3] == b and c[4] == a
end
local ar, ag, ab = UI.Accent()
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "the current line shows the accent at SELECTED_ALPHA")
eq(Wash(lines[1]):IsShown(), false, "other lines show no wash")
env.Fire(lines[1], "OnEnter")
ok(Is(Wash(lines[1]), 1, 1, 1, UI.HOVER_ALPHA), "hover shows white at HOVER_ALPHA")
env.Fire(lines[1], "OnLeave")
eq(Wash(lines[1]):IsShown(), false, "leave clears the hover")
env.Fire(lines[2], "OnEnter")
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "hovering the current line keeps the accent (intended: no white wash)")
env.Fire(lines[2], "OnLeave")
ok(Is(Wash(lines[2]), ar, ag, ab, UI.SELECTED_ALPHA), "the current line stays accent after leave")
eq(Wash(lines[1]).layer, "BACKGROUND", "manual wash")

env.Fire(lines[3], "OnClick")
eq(selected[1], "books", "a click selects the section id"); eq(#selected, 1)

UI.Accent = function() return 0.2, 0.4, 0.6 end
for _, fn in ipairs(looks) do fn() end
ok(Is(Wash(lines[2]), 0.2, 0.4, 0.6, UI.SELECTED_ALPHA), "the selection repaints on a looks change")
ok(#looks > 0, "the rail registered for looks changes")

eq(rail.rule:GetWidth(), 1, "the rule is 1 px")
local point = rail.rule.points
local anchors = {}
for _, p in ipairs(point) do anchors[p[1]] = true end
ok(anchors.TOPRIGHT and anchors.BOTTOMRIGHT, "the rule sits at the right edge")
local rr, rg, rb, ra = UI.RuleColor()
local rc = rail.rule.colorTexture
ok(rc and rc[1] == rr and rc[2] == rg and rc[3] == rb and rc[4] == ra, "the rule is painted through PaintRule")

rail:Update({ sections[1] }, "today", {}, { { text = "Farm: 3", section = "helpers" } })
eq(#Shown(rail.lines), 1, "fewer sections hide the extra lines")
eq(#Shown(rail.labels), 0, "and the extra labels")
eq(rail.lines[1].title.text, "Today")
ok(Is(rail.lines[1].hl, 0.2, 0.4, 0.6, UI.SELECTED_ALPHA), "the current section moved")

rail:Update({ sections[2], sections[3] }, "books", {}, {})
eq(#Shown(rail.labels), 0, "a group whose sections are all absent draws no label")


-- count styles
do
    local wr, wg, wb = UI.Style.Color("warn")
    rail:Update(sections, "today", { reputation = { text = "+27%", style = "warn" } }, {})
    local cc = Shown(rail.lines)[2].count.textColor
    ok(cc[1] == wr and cc[2] == wg and cc[3] == wb, "a count style colours the count")
    rail:Update(sections, "today", { reputation = { text = "+27%", style = "nonsense" } }, {})
    ok(White(Shown(rail.lines)[2].count), "an unknown colour name draws white")
    rail:Update(sections, "today", { books = { text = "40/40", style = "done" } }, {})
    local books = Shown(rail.lines)[3]
    eq(books.count:IsShown(), false); eq(books.doneIcon:IsShown(), true)
    eq(books.doneIcon.points[1][1], "RIGHT"); eq(books.doneIcon.points[1][4], -L.LABEL_X); ok(books.doneIcon.height <= 12 and books.doneIcon.width <= 12)
    eq(books.title:GetWidth(), 149 - 32 - L.LABEL_X - books.doneIcon.width - L.ROW_GAP, "the title leaves exactly the check's room")
    rail:Update(sections, "today", { books = { text = "31/40" } }, {})
    eq(books.doneIcon:IsShown(), false); eq(books.count:GetText(), "31/40"); ok(Grey(books.count), "no style is grey again")
    rail:Update(sections, "today", { reputation = { text = "1", style = "warn" }, books = { text = "31/40" } }, {})
    ok(Grey(Shown(rail.lines)[3].count), "a colour does not stick to another line")
    rail:Update(sections, "today", {}, {})
    eq(books.doneIcon:IsShown(), false); eq(books.count:IsShown(), false)
    eq(books.title:GetWidth(), 149 - 32 - L.LABEL_X, "no count, full title")
end

-- looks change repaints the art
do
    local T = UI.Textures
    local apply, skinned = T.Apply, false
    T.Apply = function(tex, name)
        local ok = apply(tex, name)
        if skinned and ok then tex.file = "skin:" .. name end
        return ok
    end
    rail:Update(sections, "today", { books = { text = "40/40", style = "done" } }, {})
    local sl = Shown(rail.lines)
    ok(not tostring(sl[1].icon.file):find("skin:", 1, true))
    skinned = true
    for _, fn in ipairs(looks) do fn() end
    eq(sl[1].icon.file, "skin:hubFeatures", "the section icon follows a looks change")
    ok(tostring(sl[3].doneIcon.file):find("skin:", 1, true), "so does the done check")
    ok(sl[3].doneIcon.height <= 12)
    eq(sl[3].count:IsShown(), false)
    skinned = false
    rail:Update(sections, "today", {}, { { text = "Run", icon = "hubFeatures" }, { text = "File", iconFile = 134400 } })
    local rl = Shown(rail.runLines)
    ok(not tostring(rl[1].icon.file):find("skin:", 1, true))
    skinned = true
    for _, fn in ipairs(looks) do fn() end
    eq(rl[1].icon.file, "skin:hubFeatures", "a running entry's icon follows a looks change")
    eq(rl[2].icon.file, 134400, "a file icon is left alone")
    T.Apply = apply
end

-- a hovered section line whose title is cut keeps its tooltip across updates
do
    local longSections = { Sec("today", "start", "Today", "hubFeatures"), Sec("long", "start", "A section title that is far too long to fit") }
    rail:Update(longSections, "today", {}, {})
    local line = Shown(rail.lines)[2]
    env.Fire(line, "OnEnter")
    eq(env.tooltip.shown, true); eq(env.tooltip.owner, line)
    line.mouseOver = true
    rail:Update(longSections, "today", {}, {})
    eq(env.tooltip.shown, true, "a hovered cut title keeps its tooltip across an update"); eq(env.tooltip.owner, line)
    line.mouseOver = false
    rail:Update(longSections, "today", {}, {})
    eq(env.tooltip.shown, false, "a line the mouse left shows none")
    line.mouseOver = true
    rail:Update({ longSections[1], Sec("long", "start", "Short") }, "today", {}, {})
    eq(env.tooltip.shown, false, "an uncut title shows none")
    line.mouseOver = false
end

-- reuse of pooled lines
local gone = Sec("gone", "quests", "Gone")
rail:Update({ sections[1], sections[2], gone }, "today", { gone = { text = "9/9" }, reputation = { text = "1" } }, {})
local reused = Shown(rail.lines)
eq(reused[3].count.text, "9/9")
rail:Update({ sections[1], sections[2], Sec("fresh", "quests", "Fresh") }, "today", {}, {})
reused = Shown(rail.lines)
eq(reused[3].title.text, "Fresh"); eq(reused[3].count.text, "", "the old count text is gone")
eq(reused[3].count:IsShown(), false); eq(reused[2].count:IsShown(), false)
env.Fire(reused[3], "OnClick")
eq(selected[#selected], "fresh", "a reused section line calls the new id")

-- cut section titles
local wide = Sec("long", "start", "A very long section title that is cut off")
rail:Update({ wide, sections[2] }, "reputation", { long = "3 stops" }, {})
local first = Shown(rail.lines)[1]
env.Fire(first, "OnEnter")
eq(env.tooltip.shown, true, "a cut title shows a tooltip"); eq(env.tooltip.text, wide.title, "with the full title")
env.Fire(first, "OnLeave")
eq(env.tooltip.shown, false)
local second = Shown(rail.lines)[2]
env.Fire(second, "OnEnter")
eq(env.tooltip.shown, false, "an uncut title shows none")
env.Fire(second, "OnLeave")

do
    local withSettings = { Sec("today", "start", "Today"), Sec("settings", "settings", "Settings") }
    rail:Update(withSettings, "today", {}, {})
    eq(#Shown(rail.labels), 0, "the settings group draws no label")
    eq(#Shown(rail.lines), 2, "the settings group draws a line")
    eq(rail.lines[2].points[1][1], "BOTTOMLEFT")
    eq(rail.lines[2].points[1][5], L.BOTTOM, "Settings anchored at bottom")
    rail:Update(withSettings, "settings", {}, { { text = "Tracking" } })
    eq(rail.runLines[1].points[1][5], L.BOTTOM + L.HEADER_H + L.GROUP_GAP, "active entries clear Settings")
    rail:Update(withSettings, "settings", {}, { { text = "One" }, { text = "Two" }, { text = "Three" } })
    eq(rail.moreSlot.points[1][5], rail.bottomInset, "overflow hit area clears Settings")
end

do
    local function Settings(id) return { id = id, group = "settings", order = 1, title = "S", build = function() end, show = function() end } end
    local good, err = pcall(ns.Hub.AddFeature, { key = "X", hub = { section = Settings("s1") } })
    eq(good, false); ok(tostring(err):find("feature X section s1: the settings group is for the core only", 1, true), tostring(err))
    ok(pcall(ns.Hub.RegisterSection, Settings("s2")), "the core registers a settings section")
end
