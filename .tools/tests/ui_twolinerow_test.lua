local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Grid", "IconButton", "ProgressBar", "TwoLineRow" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

local page = CreateFrame("Frame")
local function Size(fs) return select(2, fs:GetFont()) end
local function Is(fs, name)
    local r, g, b = UI.Style.Color(name)
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function Tool(icon) return UI.IconButton(page, { size = 16, icon = icon or "add" }) end
local MEDIA = "Interface\\AddOns\\KlausisLittleHelpers\\Media\\hub-features.png"

local clicks = {}
local row = UI.TwoLineRow(page, { height = 36, onClick = function(r, b) clicks[#clicks + 1] = { r, b } end })
row:SetRowWidth(300)
eq(row:GetHeight(), 36); eq(row:GetWidth(), 300)
row:Set({ icon = "hubFeatures", title = "Quest turn-ins", detail = "Kalimdor" })
eq(row.icon.file, MEDIA); eq(row.icon:GetWidth(), 16); eq(row.icon:GetHeight(), 16)
local ip = row.icon.points[1]
eq(ip[1], "CENTER"); eq(ip[2], row); eq(ip[3], "TOPLEFT"); eq(ip[4], 14); eq(ip[5], -18)
eq(row.icon:GetParent(), row.content)
local tp = row.title.points[1]
eq(tp[1], "TOPLEFT"); eq(tp[2], row); eq(tp[3], "TOPLEFT"); eq(tp[4], 28); eq(tp[5], -4)
eq(Size(row.title), 12); ok(Is(row.title, "gold")); eq(row.title:GetText(), "Quest turn-ins")
local dp = row.detail.points[1]
eq(dp[1], "TOPLEFT"); eq(dp[4], 28); eq(dp[5], -20)
eq(Size(row.detail), 10); ok(Is(row.detail, "grey")); eq(row.detail:GetText(), "Kalimdor")

local big = UI.TwoLineRow(page, { height = 36, iconSize = 20 })
big:Set({ icon = "hubFeatures", title = "x" })
eq(big.title.points[1][4], 32); eq(big.icon:GetWidth(), 20); eq(big.icon.points[1][4], 16)

local f = UI.TwoLineRow(page, { height = 36 })
f:Set({ iconFile = 134400, title = "x" })
eq(f.icon.file, 134400); eq(f.icon.texCoord[1], 0.08); ok(math.abs(f.icon.texCoord[2] - 0.92) < 1e-9)
eq(f.icon:GetWidth(), 16)
f:Set({ icon = "nope", title = "x" })
eq(f.icon:GetWidth(), UI.Textures.DOT); ok(f.icon:IsShown())
f:Set({ title = "x" })
eq(f.icon:IsShown(), false, "no icon hides it")
eq(f.title.points[1][4], 28, "the title keeps its x")

row:Set({ icon = "hubFeatures", title = "Quest turn-ins", detail = "Kalimdor", value = "+350", valueColor = "green" })
local vp = row.value.points[1]
eq(vp[1], "RIGHT"); eq(vp[2], row); eq(vp[3], "RIGHT"); eq(vp[4], -6); eq(vp[5], 0)
ok(Is(row.value, "green")); eq(Size(row.value), 12); eq(row.value:GetText(), "+350")
row:Set({ icon = "hubFeatures", title = "T", value = "9" })
ok(Is(row.value, "white"), "default value colour")
row:Set({ title = "T", value = 12 })
eq(row.value:GetText(), "12")
row:Set({ title = "T", value = "1", valueColor = "nonsense" })
ok(Is(row.value, "white"), "an unknown colour shows white")

local t1, t2, t3 = Tool("add"), Tool("skip"), Tool("reset")
row:Set({ icon = "hubFeatures", title = "Quest turn-ins", detail = "Kalimdor", value = "+350" })
row:SetTools({ t1, t2 })
eq(t1:GetParent(), row); eq(t1.points[1][1], "RIGHT"); eq(t1.points[1][2], row); eq(t1.points[1][3], "RIGHT"); eq(t1.points[1][4], -6)
eq(t2.points[1][2], t1); eq(t2.points[1][3], "LEFT"); eq(t2.points[1][4], -4)
eq(row.value.points[1][2], t2); eq(row.value.points[1][3], "LEFT"); eq(row.value.points[1][4], -4)
ok(t1:IsShown() and t2:IsShown())
row:SetTools({ t2 })
eq(t1:IsShown(), false, "a tool missing from the new list hides")
eq(t2.points[1][2], row); eq(t2.points[1][4], -6); eq(row.value.points[1][2], t2)
row:SetTools({ t1, t2 }); ok(t1:IsShown())
t1:Hide(); row:Layout()
eq(t2.points[1][2], row, "a hidden tool leaves the chain")
eq(row.value.points[1][2], t2)
t1:Show(); row:Layout()
row:SetTools(nil)
ok(not t1:IsShown() and not t2:IsShown())
eq(row.value.points[1][2], row); eq(row.value.points[1][4], -6)
row:SetTools({ t1 }); row:SetTools({})
ok(not t1:IsShown()); eq(row.value.points[1][4], -6)
local t4 = Tool("skip")
row:SetTools({ t1, t2, t3 })
ok(t3:IsShown()); eq(t3.points[1][2], t2); eq(t3.points[1][4], -4)
eq(row.value.points[1][2], t3, "the value sits left of the third tool")
row:SetTools(nil)
ok(not pcall(row.SetTools, row, { t1, t2, t3, t4 }), "a fourth tool asserts")

row:SetTools({ t1, t2 })
local before = UI.TextWidth(row.value)
eq(row.title:GetWidth(), 300 - 28 - (6 + 16 + 4 + 16 + 4 + before + 8), "the title ends 8 px before the value")
eq(row.detail:GetWidth(), 300 - 28 - (6 + 16 + 4 + 16 + 4 + before + 8))
row:SetRowWidth(200)
eq(row.title:GetWidth(), 200 - 28 - (6 + 16 + 4 + 16 + 4 + before + 8), "SetRowWidth re-fits")
row:SetRowWidth(300)
row:Set({ title = "T" })
eq(row.title:GetWidth(), 300 - 28 - (6 + 16 + 4 + 16 + 4), "no value: the title ends at the value place")
row:SetTools(nil)
eq(row.title:GetWidth(), 300 - 28 - 6)

row:Set({ icon = "hubFeatures", title = "Quest turn-ins", detail = "Kalimdor", value = "+350", tooltip = { { left = "A", gold = true } }, dim = true })
row:Set({ title = "Plain" })
eq(row.value:GetText() or "", ""); eq(row.detail:GetText() or "", ""); eq(row.icon:IsShown(), false)
eq(row.content:GetAlpha(), 1, "Set without dim clears it")
env.tooltip.shown = false
env.Fire(row, "OnEnter")
eq(env.tooltip.shown, false, "Set without tooltip clears the old one")
env.Fire(row, "OnLeave")

env.Fire(row, "OnEnter")
ok(row.hl:IsShown()); local c = row.hl.colorTexture
eq(c[1], 1); eq(c[2], 1); eq(c[3], 1); eq(c[4], UI.HOVER_ALPHA)
env.Fire(row, "OnLeave"); eq(row.hl:IsShown(), false)

local ar, ag, ab = UI.Accent()
row:SetSelected(true)
ok(row.selected and row.hl:IsShown())
c = row.hl.colorTexture; eq(c[1], ar); eq(c[2], ag); eq(c[3], ab); eq(c[4], UI.SELECTED_ALPHA)
ok(row.bar:IsShown()); eq(row.bar:GetWidth(), 2)
eq(row.bar.points[1][1], "TOPLEFT"); eq(row.bar.points[2][1], "BOTTOMLEFT")
c = row.bar.colorTexture; eq(c[1], ar); eq(c[4], 1)
env.Fire(row, "OnEnter"); eq(row.hl.colorTexture[4], UI.SELECTED_ALPHA, "hover keeps the accent")
env.Fire(row, "OnLeave"); ok(row.hl:IsShown() and row.bar:IsShown(), "leave keeps both")
UI.Accent = function() return 0.1, 0.2, 0.3 end
row:OnLooksChanged()
eq(row.hl.colorTexture[1], 0.1); eq(row.bar.colorTexture[3], 0.3)
UI.Accent = function() return ar, ag, ab end
row:OnLooksChanged()
row:SetSelected(false)
eq(row.hl:IsShown(), false); eq(row.bar:IsShown(), false)

row:SetTools({ t1 }); t1.icon:SetAlpha(0.5)
row:SetDim(true)
eq(row.content:GetAlpha(), UI.IDLE_ALPHA); eq(t1.icon:GetAlpha(), 0.5, "tools keep their alpha")
row:SetDim(false); eq(row.content:GetAlpha(), 1)
row:Set({ title = "Dimmed", dim = true }); eq(row.content:GetAlpha(), UI.IDLE_ALPHA)
row:Set({ title = "Dimmed" })

env.Fire(t1, "OnEnter")
ok(row.hl:IsShown(), "hovering a tool keeps the row wash, as the Books row does")
env.Fire(t1, "OnLeave"); eq(row.hl:IsShown(), false)
row:SetTools(nil)

row:Click("LeftButton"); row:Click("RightButton")
eq(#clicks, 2); eq(clicks[1][1], row); eq(clicks[1][2], "LeftButton"); eq(clicks[2][2], "RightButton")

local tipRow = UI.TwoLineRow(page, { height = 36 })
tipRow:SetRowWidth(300)
tipRow:Set({ title = "Quest turn-ins", detail = "x", tooltip = { { left = "Quest turn-ins", gold = true }, { left = "2 ready" } } })
env.tooltip.shown = false
env.Fire(tipRow, "OnEnter")
ok(env.tooltip.shown); eq(env.tooltip.lines[1].left, "Quest turn-ins"); eq(env.tooltip.lines[2].left, "2 ready")
env.Fire(tipRow, "OnLeave"); eq(env.tooltip.shown, false)

local calls = 0
tipRow:Set({ title = "T", tooltip = function() calls = calls + 1; return { { left = "Lazy", gold = true } } end })
eq(calls, 0, "a tooltip function waits for hover")
env.Fire(tipRow, "OnEnter"); eq(calls, 1); eq(env.tooltip.lines[1].left, "Lazy")
env.Fire(tipRow, "OnLeave")
tipRow:Set({ title = "T", tooltip = function() return nil end })
env.tooltip.shown = false
env.Fire(tipRow, "OnEnter"); eq(env.tooltip.shown, false, "a nil tooltip shows nothing")
env.Fire(tipRow, "OnLeave")

local isCut = UI.IsCut
tipRow:Set({ title = "Cut title", detail = "Cut detail" })
env.tooltip.shown = false
env.Fire(tipRow, "OnEnter"); eq(env.tooltip.shown, false, "uncut and no tooltip: none")
env.Fire(tipRow, "OnLeave")
UI.IsCut = function() return true end
env.Fire(tipRow, "OnEnter")
ok(env.tooltip.shown); eq(#env.tooltip.lines, 2)
eq(env.tooltip.lines[1].left, "Cut title"); eq(env.tooltip.lines[1].r, (UI.Style.Color("gold"))); eq(env.tooltip.lines[2].left, "Cut detail")
env.Fire(tipRow, "OnLeave")
tipRow:Set({ title = "Alone" })
env.Fire(tipRow, "OnEnter"); eq(#env.tooltip.lines, 1, "no detail: the title alone")
env.Fire(tipRow, "OnLeave")
UI.IsCut = isCut

local slim = UI.TwoLineRow(page, { height = 26 })
slim:SetRowWidth(300)
slim:Set({ icon = "hubFeatures", title = "Stop", detail = "ignored", note = "Orgrimmar", value = "5m" })
eq(slim:GetHeight(), 26)
local sp = slim.title.points[1]
eq(sp[1], "LEFT"); eq(sp[2], slim); eq(sp[3], "LEFT"); eq(sp[4], 28); eq(sp[5], 0)
eq(slim.icon.points[1][5], -13)
local np = slim.note.points[1]
eq(np[1], "LEFT"); eq(np[2], slim.title); eq(np[3], "RIGHT"); eq(np[4], 8)
eq(Size(slim.note), 10); ok(Is(slim.note, "grey")); eq(slim.note:GetText(), "Orgrimmar")
eq(slim.detail, nil, "a 26 px row has no line 2")
eq(slim.title:GetWidth(), UI.TextWidth(slim.title))
tipRow:Set({ title = "T", note = "ignored" })
eq(tipRow.note, nil)
slim:Set({ title = "Stop" })
eq(slim.note:GetText() or "", "")
do
    local a = UI.TwoLineRow(page, { height = 36 }); a:SetRowWidth(300)
    local b = UI.TwoLineRow(page, { height = 36 }); b:SetRowWidth(300)
    a:Set({ title = "A", tooltip = { { left = "A tip", gold = true } } })
    b:Set({ title = "B" })
    env.tooltip.shown = false
    env.Fire(a, "OnEnter")
    ok(a.hl:IsShown() and env.tooltip.shown)
    a:Hide()
    eq(a.hover, false, "hiding clears hover")
    eq(a.hl:IsShown(), false, "hiding clears the wash")
    eq(env.tooltip.shown, false, "hiding clears the tooltip")
    a:Show()
    eq(a.hl:IsShown(), false)
    a:SetSelected(true); env.Fire(a, "OnEnter"); a:Hide(); a:Show()
    ok(a.hl:IsShown(), "a selected row keeps its wash")
    a:SetSelected(false)

    a:Set({ title = "A", tooltip = { { left = "Old", gold = true } } })
    env.Fire(a, "OnEnter")
    eq(env.tooltip.lines[1].left, "Old")
    a:Set({ title = "A", tooltip = { { left = "New", gold = true } } })
    eq(env.tooltip.lines[1].left, "New", "Set while hovered refreshes the tooltip")
    a:Set({ title = "A" })
    eq(env.tooltip.shown, false, "Set without a tooltip while hovered hides it")
    env.Fire(a, "OnLeave")

    local tool = Tool("add")
    a:SetTools({ tool })
    b:SetTools({ tool })
    eq(tool:GetParent(), b)
    env.Fire(tool, "OnEnter")
    ok(b.hl:IsShown(), "the tool paints the row that owns it now")
    eq(a.hl:IsShown(), false)
    env.Fire(tool, "OnLeave"); eq(b.hl:IsShown(), false)
    b:SetTools(nil)
    env.Fire(tool, "OnEnter")
    eq(b.hl:IsShown(), false, "a dropped tool paints nothing")
    ok(tool:GetFrameLevel() > 0)
    b:SetTools({ tool })
    ok(tool:GetFrameLevel() > b.content:GetFrameLevel(), "tools sit above the row content")
    eq(b.value.justifyH, "RIGHT")
    b:Set({ title = "B", value = "5" })
    eq(b.value.justifyH, "RIGHT", "Set keeps the value right-justified")
    b:SetTools(nil)

    local r = UI.TwoLineRow(page, { height = 36 })
    r:Set({ icon = "foldOpen", title = "x" })
    r:Set({ iconFile = 134400, title = "x" })
    ok(r.icon.rotation == nil or r.icon.rotation == 0, "a file icon clears an earlier rotation")
    eq(r.icon:GetWidth(), 16)

    local w = UI.TwoLineRow(page, { height = 36 })
    w:Set({ title = "T", value = "9" })
    w:SetWidth(240)
    env.Fire(w, "OnSizeChanged", 240, 36)
    eq(w.title:GetWidth(), 240 - 28 - 6 - UI.TextWidth(w.value) - 8, "a size change re-fits the text")

    local n = UI.TwoLineRow(page, { height = 26 }); n:SetRowWidth(300)
    n:Set({ title = "Stop", note = "Orgrimmar" })
    UI.IsCut = function(fs) return fs == n.note end
    env.Fire(n, "OnEnter")
    eq(#env.tooltip.lines, 2); eq(env.tooltip.lines[1].left, "Stop"); eq(env.tooltip.lines[2].left, "Orgrimmar")
    env.Fire(n, "OnLeave")
    UI.IsCut = isCut
end
do
    local a = UI.TwoLineRow(page, { height = 36 }); a:SetRowWidth(300)
    local b = UI.TwoLineRow(page, { height = 36 }); b:SetRowWidth(300)
    a:Set({ title = "A", value = "1" }); b:Set({ title = "B" })
    local tool = Tool("add")
    a:SetTools({ tool })
    eq(a.value.points[1][2], tool)
    b:SetTools({ tool })
    eq(a.value.points[1][2], a, "A's value returns to its place")
    eq(a.value.points[1][4], -6)
    a:Layout()
    eq(tool.points[1][2], b, "A's layout leaves the tool with B")
    ok(tool:IsShown())
    a:SetTools(nil)
    ok(tool:IsShown(), "A dropping its list leaves B's tool shown")
    eq(tool.klhRow, b)
    b:SetTools(nil)
    ok(not tool:IsShown())

    local n = UI.TwoLineRow(page, { height = 26 }); n:SetRowWidth(60)
    n:Set({ title = "A long stop title", note = "Orgrimmar" })
    ok(not n.note:IsShown())
    env.tooltip.shown = false
    env.Fire(n, "OnEnter")
    ok(env.tooltip.shown, "a note hidden for lack of room counts as cut")
    eq(env.tooltip.lines[2].left, "Orgrimmar")
    env.Fire(n, "OnLeave")
end
do
    local r = UI.TwoLineRow(page, { height = 36 }); r:SetRowWidth(300)
    r:Set({ title = "Wanted", detail = "Requires: Auctionator", detailColor = "red" })
    ok(Is(r.detail, "red"), "detailColor paints line 2")
    eq(Size(r.detail), 10)
    r:Set({ title = "Wanted", detail = "Off" })
    ok(Is(r.detail, "grey"), "Set resets line 2 to grey")
    r:Set({ title = "Wanted", detail = "x", detailColor = 5 })
    ok(Is(r.detail, "grey"), "a non-string detailColor is ignored")
    r:Set({ title = "T", titleColor = {}, valueColor = 3, value = "1" })
    ok(Is(r.title, "gold") and Is(r.value, "white"), "non-string colour names are ignored")

    r:Set({ title = "Nothing ready right now." })
    local cp = r.title.points[1]
    eq(#r.title.points, 1); eq(cp[1], "LEFT"); eq(cp[2], r); eq(cp[3], "LEFT"); eq(cp[4], 28); eq(cp[5], 0, "a 36 px row without line 2 centres its title")
    r:Set({ title = "Back", detail = "Line 2" })
    cp = r.title.points[1]
    eq(#r.title.points, 1); eq(cp[1], "TOPLEFT"); eq(cp[5], -4, "line 2 puts the title back on top")

    r:Set({ icon = "writHigh", iconColor = "warn", title = "Tinted" })
    local vc = r.icon.vertexColor
    local wr, wg, wb = UI.Style.Color("warn")
    eq(vc[1], wr); eq(vc[2], wg); eq(vc[3], wb)
    r:Set({ icon = "add", title = "Plain" })
    vc = r.icon.vertexColor
    ok(vc == nil or (vc[1] == 1 and vc[2] == 1 and vc[3] == 1), "a pooled row drops the old tint")
    r:Set({ icon = "writHigh", iconColor = { 0.2, 0.3, 0.4 }, title = "Rgb" })
    vc = r.icon.vertexColor; eq(vc[1], 0.2); eq(vc[3], 0.4)
    r.icon:SetDesaturated(true); r.icon:SetRotation(1); r.icon:SetTexCoord(0.1, 0.2, 0.3, 0.4); r.icon:SetSize(3, 3)
    r:Set({ icon = "add", title = "Reset" })
    eq(r.icon.desaturated, false, "desaturation resets"); ok(r.icon.rotation == nil or r.icon.rotation == 0, "rotation resets")
    eq(r.icon:GetWidth(), UI.Textures.DrawDims("add", 16))
    local tc = r.icon.texCoord
    ok(tc == nil or (tc[1] == 0 and tc[2] == 1 and tc[3] == 0 and tc[4] == 1), "tex coords reset")
    r:Set({ iconFile = 134400, iconColor = "grey", title = "File" })
    local gr = UI.Style.Color("grey"); eq(r.icon.vertexColor[1], gr, "iconColor tints a file icon too")

    r:Set({ done = true, title = "Nothing ready right now." })
    ok(r.icon:IsShown(), "done shows the check")
    local probe = page:CreateTexture()
    local dw, dh, dname = UI.Textures.ApplyDone(probe, 16)
    eq(r.icon:GetWidth(), dw); eq(r.icon:GetHeight(), dh)
    eq(r.icon.file, probe.file); eq(r.icon.atlas, probe.atlas)
    ok(dname ~= nil)
    r:Set({ title = "No check" })
    eq(r.icon:IsShown(), false, "done clears on the next Set")

    eq(r.progress, nil, "no bar until one is asked for")
    r:Set({ title = "Rep: Argent Dawn", detail = "Honored", bar = { cur = 30, max = 120, color = { 0.1, 0.6, 0.2 } } })
    local bar = r.progress
    ok(bar and bar:IsShown(), "the bar shows")
    eq(bar:GetHeight(), 4)
    local bp = bar.points[1]
    eq(bp[1], "TOPLEFT"); eq(bp[2], r); eq(bp[4], 28); eq(bp[5], -32)
    eq(bar:GetWidth(), r.detail:GetWidth(), "the bar is as wide as line 2")
    eq(bar.fill:GetWidth(), bar:GetWidth() * 0.25)
    eq(bar.fill.colorTexture[1], 0.1); eq(bar.fill.colorTexture[2], 0.6)
    ns.Reputation = { Color = function(reaction) return reaction / 10, 0.5, 0.5 end }
    r:Set({ title = "Rep", detail = "Revered", bar = { cur = 1, max = 2, reaction = 7 } })
    eq(r.progress, bar, "the bar is made once"); eq(bar.fill.colorTexture[1], 0.7, "reaction colours through ns.Reputation")
    ns.Reputation = nil
    r:Set({ title = "Rep", detail = "x", bar = { cur = 1, max = 2 } })
    eq(bar.fill.colorTexture[1], (UI.Accent()), "no colour: the accent")
    r:SetRowWidth(250)
    eq(bar:GetWidth(), r.detail:GetWidth(), "the bar re-fits with the row")
    r:Set({ title = "Rep", detail = "x" })
    eq(bar:IsShown(), false, "Set without a bar hides it")
    local slim2 = UI.TwoLineRow(page, { height = 26 })
    ok(not pcall(slim2.Set, slim2, { title = "x", bar = { cur = 1, max = 2 } }), "a 26 px row has no bar")
end
do
    local r = UI.TwoLineRow(page, { height = 36 })
    r:SetRowWidth(300)
    local tool = UI.IconButton(page, { size = 16, icon = "add", tooltip = { { left = "Tool verb", gold = true }, { left = "Tool detail", grey = true } } })
    r:SetTools({ tool })
    local function Set() r:Set({ title = "Row title", detail = "d", value = "1", tooltip = { { left = "Row tip", gold = true }, { left = "row line" } } }) end
    Set()
    env.Fire(r, "OnEnter"); eq(env.tooltip.lines[1].left, "Row tip")
    env.Fire(tool, "OnEnter"); eq(env.tooltip.lines[1].left, "Tool verb")
    Set(); Set()
    eq(env.tooltip.shown, true); eq(env.tooltip.lines[1].left, "Tool verb", "a Set while a tool is hovered keeps the tool's tooltip")
    r:SetRowWidth(280); eq(env.tooltip.lines[1].left, "Tool verb", "so does a re-fit"); ok(r.hl:IsShown(), "the row wash stays")
    env.Fire(tool, "OnLeave"); env.Fire(r, "OnEnter"); eq(env.tooltip.lines[1].left, "Row tip", "leaving the tool onto the row brings the row tooltip back")
    Set(); eq(env.tooltip.lines[1].left, "Row tip")
    env.Fire(tool, "OnEnter"); r:Hide()
    eq(env.tooltip.shown, false, "hiding the row clears the tool's tooltip"); eq(r.hover, false); eq(r.toolHover, false); eq(r.hl:IsShown(), false)
    eq(tool.klhHover, false, "and the tool's own hover flag, since its OnLeave may never come")
    r:Show(); r:SetTools({ tool })
    eq(r.hover, false, "a later SetTools does not light the row"); eq(r.hl:IsShown(), false); eq(env.tooltip.shown, false, "and shows no tooltip")
end
do
    local function NewTool() return UI.IconButton(page, { size = 16, icon = "add", tooltip = { { left = "Tool verb", gold = true }, { left = "d", grey = true } } }) end
    local function Make() local r = UI.TwoLineRow(page, { height = 36 }); r:SetRowWidth(300); return r end
    local function Set(r) r:Set({ title = "T", detail = "d", tooltip = { { left = "Row tip", gold = true }, { left = "x" } } }) end
    local r, tool = Make(), NewTool()
    r:SetTools({ tool }); Set(r)
    env.Fire(tool, "OnEnter"); r:SetTools({})
    eq(r.toolHover, false, "dropping a hovered tool clears the flag"); eq(env.tooltip.shown, false, "and its tooltip"); eq(r.hover, false)
    env.Fire(r, "OnEnter"); Set(r); eq(env.tooltip.lines[1].left, "Row tip", "the row tooltip refreshes again")
    local r2, tb = Make(), NewTool()
    r2:SetTools({ tb }); Set(r2)
    env.Fire(tb, "OnEnter"); env.Fire(r2, "OnLeave"); eq(r2.toolHover, false)
    env.Fire(tb, "OnEnter"); env.Fire(r2, "OnEnter"); eq(r2.toolHover, false, "the row's own enter clears a stuck flag")
    local r3, tc = Make(), NewTool()
    r3:SetTools({ tc }); Set(r3)
    env.Fire(tc, "OnEnter")
    local r4 = Make(); Set(r4)
    r4:SetTools({ tc })
    eq(r3.hover, false, "the old owner lets go"); eq(r4.hover, true, "the new owner takes over the hover"); eq(r4.toolHover, true); ok(r4.hl:IsShown())
    env.Fire(tc, "OnLeave"); eq(r4.hover, false); eq(r4.hl:IsShown(), false)
end
do
    local gap = UI.Layout.ROW_GAP
    local slotted = UI.TwoLineRow(page, { height = 26, toolSlots = 2 }); slotted:SetRowWidth(300)
    local a, b = Tool("add"), Tool("skip")
    slotted:Set({ title = "Quests", value = "+3" })
    eq(slotted.value.points[1][2], slotted); eq(slotted.value.points[1][4], -(6 + 2 * (16 + gap)), "the value clears both slots without tools")
    slotted:SetTools({ a, b })
    eq(a.points[1][4], -6); eq(b.points[1][4], -(6 + 16 + gap), "each tool has its own slot")
    b:Hide(); slotted:Layout()
    eq(a.points[1][4], -6); eq(slotted.value.points[1][4], -(6 + 2 * (16 + gap)), "a hidden tool keeps its slot")
    a:Hide(); b:Show(); slotted:Layout()
    eq(b.points[1][4], -(6 + 16 + gap), "a tool does not close up over a hidden one")
    local titleEnd = slotted.title.points[1][4] + slotted.title:GetWidth()
    ok(titleEnd <= 300 - (6 + 2 * (16 + gap)), "the title ends before the value column")
    ok(not pcall(slotted.SetTools, slotted, { a, b, Tool("reset") }), "more tools than slots asserts")
    ok(not pcall(UI.TwoLineRow, page, { height = 26, toolSlots = 4 }), "at most three slots")
    ok(not pcall(UI.TwoLineRow, page, { height = 26, toolSlots = 0 }), "at least one slot")
end
env.Restore()
