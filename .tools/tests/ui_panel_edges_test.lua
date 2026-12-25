local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Grid", "ScrollArea", "EmptyState", "IconButton",
    "ZoneHeader", "ProgressBar", "TwoLineRow", "ColumnHeader", "Panel" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local L = UI.Layout

local page = CreateFrame("Frame")
page:SetSize(800, 470)
local function Row(h) local f = CreateFrame("Frame", nil, page); f:SetHeight(h); return f end
local function Tool(icon) return UI.IconButton(page, { size = 16, icon = icon or "add" }) end
local function Text(n) return string.rep("x", n) end

local sp = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Scroll", scroll = true })
eq(sp:Stack({}), 0); eq(sp.area.contentHeight, 0)
eq(sp:Stack(nil), 0); eq(sp.area.contentHeight, 0)
local flat = UI.Panel(page, { slot = { 6, 6, 0, 2 }, title = "Flat" })
eq(flat:Stack(nil), 0); eq(flat:Stack({}), 0)

local bare = UI.Panel(page, { slot = { 0, 6, 0, 4 }, header = false, footer = true })
eq(bare.header:IsShown(), false, "no header strip"); eq(bare.rule:IsShown(), false, "no header rule")
eq(bare.body.points[1][5], 0, "the body starts at the top"); eq(bare:BodyHeight(), bare:GetHeight() - L.HEADER_H, "only the footer is taken off")
eq(bare.body:GetHeight(), bare:BodyHeight())

local r1, r2, r3 = Row(20), Row(20), Row(20)
sp:Stack({ r1, r2, r3 })
sp:Stack({ r1, r2, r3 })
eq(#r1.points, 1, "stacking again keeps one anchor per frame"); eq(#r3.points, 1)
eq(sp:Stack({ r1 }), 20); eq(sp.area.contentHeight, 20)
eq(#r1.points, 1); eq(r1.points[1][5], 0)
eq(#r2.points, 0, "a dropped frame loses its anchors"); eq(#r3.points, 0)
eq(r2:IsShown(), false, "a dropped frame is hidden"); eq(r3:IsShown(), false)
ok(r1:IsShown(), "a kept frame stays shown")
eq(sp:Stack({ r2, r1 }), 44); eq(r2.points[1][5], 0); eq(r1.points[1][5], -24)
ok(r2:IsShown(), "a frame stacked again after a drop is shown")
r1:Hide(); sp:Stack({ r2, r1 }); ok(r1:IsShown(), "stacking shows a hidden frame")

local sized = Row(10); local got
function sized:SetRowWidth(w) got = w end
sp:Stack({ sized }); eq(got, 368, "SetRowWidth wins over SetWidth")
eq(sized:GetWidth(), 0)

local zh = UI.ZoneHeader(page)
eq(zh:GetHeight(), 26)
local x1, x2 = Row(36), Row(36)
eq(sp:Stack({ x1, zh, x2 }), 36 + L.GROUP_GAP + 26 + L.ROW_GAP + 36)
eq(zh.points[1][5], -(36 + L.GROUP_GAP)); eq(x2.points[1][5], -(36 + L.GROUP_GAP + 26 + L.ROW_GAP))
eq(sp:Stack({ zh, x1 }), 26 + L.ROW_GAP + 36); eq(zh.points[1][5], 0, "a first header has no group gap")
eq(zh:GetWidth(), 368)

local cp = UI.Panel(page, { slot = { 0, 6, 4, 2 }, title = "Counted", count = "6", note = "a note" })
eq(cp.note.points[1][2], cp.count); eq(cp.note.points[1][4], 8)
ok(cp.note:IsShown() and cp.count:IsShown())
cp:SetCount(nil)
eq(cp.count:IsShown(), false, "nil count hides it"); eq(cp.note.points[1][2], cp.title); ok(cp.note:IsShown())
cp:SetCount(""); eq(cp.count:IsShown(), false)
cp:SetNote(nil); eq(cp.note:IsShown(), false)
cp:SetCount("3"); eq(cp.count:IsShown(), true); eq(cp.count.points[1][2], cp.title)
cp:SetNote("back"); eq(cp.note.points[1][2], cp.count)
cp:SetTitle(nil); eq(cp.title:GetText(), "")

local n = UI.Panel(page, { slot = { 0, 3, 0, 2 }, title = Text(20), note = Text(30) })
eq(n.note:GetWidth(), 177 - (10 + 100 + 8), "the note is cut to the room left of the title")
n:AddTool("t", Tool())
eq(n.note:GetWidth(), 177 - 16 - 4 - (10 + 100 + 8), "tools take room from the note")
n:ShowTool("t", false)
eq(n.note:GetWidth(), 177 - (10 + 100 + 8), "a hidden tool gives it back")
n:SetTitle(Text(33)); eq(n.note:IsShown(), false, "no room hides the note")
n:SetTitle(Text(20)); ok(n.note:IsShown(), "room again shows it")

local hid = Tool("skip"); hid:Hide()
flat:AddTool("h", hid)
eq(hid:IsShown(), false, "a tool added hidden stays hidden"); eq(#hid.points, 0)
flat:ShowTool("h", true); ok(hid:IsShown())
local before = #flat.header.children
ok(pcall(flat.ShowTool, flat, "nope", false), "an unknown tool key is a no-op")
eq(#flat.header.children, before)
ok(not pcall(flat.SetFooter, flat, "text"), "SetFooter without a footer asserts")
ok(not pcall(n.AddTool, n, "t", Tool()), "a duplicate tool key asserts")

local e = UI.Panel(page, { slot = { 6, 6, 2, 2 }, title = "Empty" })
local shows = 0
e.body:SetScript("OnShow", function() shows = shows + 1 end)
e:SetEmpty({ heading = "One" }); e:SetEmpty({ heading = "Two" })
eq(e.empty.heading:GetText(), "Two"); ok(e.empty:IsShown()); eq(e.body:IsShown(), false)
e:SetEmpty(nil); ok(e.body:IsShown()); eq(e.empty:IsShown(), false); eq(shows, 1, "the body comes back once")
e:SetEmpty(nil); eq(shows, 1)
local sc = UI.Panel(page, { slot = { 0, 6, 4, 2 }, title = "Scroll empty", scroll = true })
ok(sc.area:IsVisible())
sc:SetEmpty({ heading = "None" }); eq(sc.area:IsVisible(), false, "the scroll area hides while empty")
sc:SetEmpty(nil); ok(sc.area:IsVisible(), "and shows again")
eq(e:BodyWidth(), 370); ok(e.empty:GetWidth() <= e:BodyWidth())

local t = UI.Panel(page, { slot = { 6, 6, 4, 2 }, title = Text(80), count = "6" })
local hit = t.titleHit
ok(hit.mouse, "the title hit frame takes the mouse")
eq(hit:GetWidth(), t.title:GetWidth() + 6 + t.count:GetWidth()); eq(hit:GetHeight(), L.HEADER_H)
env.tooltip.shown = false
env.Fire(hit, "OnEnter")
ok(env.tooltip.shown and env.tooltip.owner == hit, "a cut title shows a tooltip")
eq(env.tooltip.lines[1].left, Text(80)); eq(t.title:GetWidth(), 382 - 10 - 10 - (6 + 5))
env.Fire(hit, "OnLeave"); ok(not env.tooltip.shown)
t:SetTitle("short"); env.Fire(hit, "OnEnter")
ok(not env.tooltip.shown, "an uncut title shows none")
local isCut = UI.IsCut
UI.IsCut = function() return true end
env.Fire(hit, "OnEnter")
UI.IsCut = isCut
ok(env.tooltip.shown and env.tooltip.lines[1].left == "short", "forced cut shows the title")
env.Fire(hit, "OnLeave")

local accent = { 0.1, 0.2, 0.3 }
local fp = UI.Panel(page, { slot = { 0, 6, 2, 2 }, title = "Looks", footer = true })
local plain = { fp.rule.colorTexture[1], fp.rule.colorTexture[2], fp.rule.colorTexture[3] }
local fns = {}
register({
    GetAccentColor = function() return accent[1], accent[2], accent[3] end,
    OnLooksChanged = function(fn) fns[#fns + 1] = fn end,
})
for _, fn in ipairs(fns) do fn() end
for _, rule in ipairs({ fp.rule, fp.footerRule }) do
    eq(rule.colorTexture[1], accent[1]); eq(rule.colorTexture[3], accent[3]); eq(rule.colorTexture[4], UI.RULE_ALPHA)
end
ok(plain[1] ~= accent[1], "the palette line was used before the skin")
accent = { 0.6, 0.5, 0.4 }
for _, fn in ipairs(fns) do fn() end
eq(fp.rule.colorTexture[1], 0.6); eq(fp.footerRule.colorTexture[2], 0.5)

do
    local cn = UI.Panel(page, { slot = { 0, 6, 2, 2 }, title = "Factions", count = Text(120) })
    cn:AddTool("t", Tool())
    local limit = 382 - L.LABEL_X - 16 - L.ROW_GAP
    ok(cn.count:GetWidth() < UI.TextWidth(cn.count), "a long count is capped")
    ok(L.LABEL_X + cn.title:GetWidth() + 6 + cn.count:GetWidth() <= limit, "title and count end before the tools")
    eq(cn.title:GetWidth(), UI.TextWidth(cn.title), "the short title keeps its width")
    env.tooltip.shown = false
    env.Fire(cn.titleHit, "OnEnter")
    ok(env.tooltip.shown, "a cut count shows in the title tooltip")
    ok(env.tooltip.lines[1].left:find(Text(120), 1, true), "with the full count")
    cn:SetCount("6")
    eq(env.tooltip.shown, false, "SetCount while hovered re-tips: nothing cut now")
    cn:SetNote(Text(200))
    ok(cn.note:IsShown() and cn.note:GetWidth() < UI.TextWidth(cn.note), "a long note is cut")
    ok(env.tooltip.shown, "a cut note shows in the title tooltip")
    ok(env.tooltip.lines[1].left:find(Text(200), 1, true), "with the full note")
    cn:SetNote("Short")
    eq(env.tooltip.shown, false)
    cn:SetTitle(Text(66))
    eq(cn.note:IsShown(), false, "no room hides the note")
    ok(env.tooltip.shown and env.tooltip.lines[1].left:find("Short", 1, true), "a hidden note shows in the title tooltip")
    cn:SetTitle(Text(90))
    ok(env.tooltip.shown and env.tooltip.lines[1].left:find(Text(90), 1, true), "SetTitle while hovered re-tips")
    cn:Hide()
    eq(env.tooltip.shown, false, "hiding the panel hides the title tooltip")
    eq(cn.titleHit.hover, false)
    cn:Show()
    cn:SetTitle(Text(95))
    eq(env.tooltip.shown, false, "no re-tip after the hover ended")

    cn:SetTitle("Factions")
    local w = cn.title:GetWidth()
    cn.title.text = "Factions and more"
    cn:OnLooksChanged()
    ok(cn.title:GetWidth() > w, "a looks change re-runs the layout")
end
do
    local panel = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Span", scroll = true })
    local function SRow() return UI.TwoLineRow(panel:Body(), { height = 36 }) end
    local a, b, c, d = SRow(), SRow(), SRow(), SRow()
    local head = UI.ZoneHeader(panel:Body(), function() end); head.stackSpan = "all"
    eq(panel:Stack({ a, b, c, head, d }, { columns = 2 }), 152)
    eq(head.points[1][4], 0); eq(head.points[1][5], -86); eq(head:GetWidth(), panel:BodyWidth())
    eq(d.points[1][4], 0, "the next frame starts column 1 again"); eq(d.points[1][5], -116)
    local other = UI.Panel(page, { slot = { 6, 6, 0, 4 }, title = "Other" })
    local moved = UI.TwoLineRow(panel:Body(), { height = 36 })
    panel:Stack({ moved }); other:Stack({ moved }); panel:Stack({})
    ok(moved:IsShown(), "a row another panel took stays shown"); eq(moved:GetParent(), other:Body())
    eq(#moved.points, 1, "and keeps its anchor")
    panel:Stack({}); other:Stack({}); other:Stack({ moved }); panel:Stack({ moved }); other:Stack({})
    eq(#moved.points, 1, "the other order keeps it too"); eq(moved:GetParent(), panel:Body())
end
env.Restore()
