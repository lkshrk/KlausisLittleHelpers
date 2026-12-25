local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Grid", "TitleBand" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local SEP = UI.Style.SEP
local grey = "|cff" .. UI.HexCode(UI.Style.Color("grey")) .. "2 running|r"

local page = CreateFrame("Frame")
local band = UI.TitleBand(page)
eq(#band.points, 1)
eq(band.points[1][1], "TOPLEFT"); eq(band.points[1][2], page); eq(band.points[1][3], "TOPLEFT")
eq(band.points[1][4], 14); eq(band.points[1][5], -8)
eq(band:GetWidth(), 772); eq(band:GetHeight(), 32)

local function size(fs) return select(2, fs:GetFont()) end
eq(size(band.title), 20)
local gr, gg, gb = UI.Style.Color("gold")
eq(band.title.textColor[1], gr); eq(band.title.textColor[2], gg); eq(band.title.textColor[3], gb)
eq(band.title.points[1][1], "LEFT"); eq(band.title.points[1][2], band); eq(band.title.points[1][3], "LEFT")
eq(band.title.points[1][4], 0); eq(band.title.points[1][5], 0)
band:SetTitle("Today"); eq(band.title:GetText(), "Today")

eq(size(band.summary), 12)
local wr, wg, wb = UI.Style.Color("white")
eq(band.summary.textColor[1], wr); eq(band.summary.textColor[2], wg); eq(band.summary.textColor[3], wb)
local sp = band.summary.points[1]
eq(sp[1], "LEFT"); eq(sp[2], band.title); eq(sp[3], "RIGHT"); eq(sp[4], 12); eq(sp[5], 0)
eq(band.summary.wordWrap, false)

band:SetSummary("6 ready now", "2 running")
eq(band.summary:GetText(), "6 ready now" .. SEP .. grey)
band:SetSummary("6 ready now")
eq(band.summary:GetText(), "6 ready now", "main only without a separator")
band:SetSummary("6 ready now", "")
eq(band.summary:GetText(), "6 ready now", "an empty rest is main only")
band:SetSummary("6 ready now", "2 running")

local function Btn(w)
    local b = UI.Style.Button(page, { text = "Go", width = w, template = "UIMenuButtonStretchTemplate" })
    b:Show()
    return b
end
local titleW = UI.TextWidth(band.title)
local fullW = 772 - titleW - 12
eq(band.summary:GetWidth(), fullW, "with no actions the summary runs to the band edge")

local a, b = Btn(60), Btn(90)
band:SetActions({ a, b })
eq(#a.points, 1); eq(a.points[1][1], "RIGHT"); eq(a.points[1][2], band); eq(a.points[1][3], "RIGHT")
eq(a.points[1][4], 0); eq(a.points[1][5], 0)
eq(#b.points, 1); eq(b.points[1][1], "RIGHT"); eq(b.points[1][2], a); eq(b.points[1][3], "LEFT")
eq(b.points[1][4], -8); eq(b.points[1][5], 0)
ok(a:IsShown() and b:IsShown())
eq(band.summary:GetWidth(), 772 - 60 - 8 - 90 - titleW - 12 - 8, "the summary ends 8 px before the leftmost action")
eq(band.summaryHit.points[1][1], "LEFT"); eq(band.summaryHit.points[1][2], band); eq(band.summaryHit.points[1][4], 0)
eq(band.summaryHit:GetWidth(), band.title:GetWidth() + 12 + band.summary:GetWidth()); eq(band.summaryHit:GetHeight(), 32)
ok(band.summaryHit.mouse, "the hit frame takes the mouse")

band:SetActions({ a, b })
eq(#a.points, 1); eq(#b.points, 1, "the same list twice keeps one anchor per frame")
local acts = band:Actions()
eq(#acts, 2); eq(acts[1], a); eq(acts[2], b, "Actions lists the shown actions in order")
acts[1] = nil; eq(#band:Actions(), 2, "a copy")
b:Hide(); eq(#band:Actions(), 1, "a hidden action is left out"); b:Show(); band:Layout()

band:SetTitle("Today and more")
local titleW2 = UI.TextWidth(band.title)
ok(titleW2 > titleW, "a longer title is wider")
eq(band.summary:GetWidth(), 772 - 60 - 8 - 90 - titleW2 - 12 - 8, "SetTitle after SetActions shrinks the summary")
band:SetTitle("Today"); titleW = UI.TextWidth(band.title)

band:SetActions({ b })
ok(not a:IsShown(), "a frame missing from the new list is hidden")
ok(b:IsShown())
eq(b.points[1][2], band); eq(b.points[1][3], "RIGHT"); eq(b.points[1][4], 0)
eq(band.summary:GetWidth(), 772 - 90 - 8 - titleW - 12)

band:SetActions(nil)
ok(not a:IsShown() and not b:IsShown(), "nil hides every action")
eq(#band:Actions(), 0)
eq(band.summary:GetWidth(), fullW)
band:SetActions({ a })
band:SetActions({})
ok(not a:IsShown(), "an empty list hides every action")
eq(band.summary:GetWidth(), fullW)

band:SetActions({ a, b })
b:Hide()
band:Layout()
eq(a.points[1][2], band, "a hidden action leaves the chain")
eq(band.summary:GetWidth(), 772 - 60 - 8 - titleW - 12, "a hidden action takes no room")
b:Show(); band:Layout()
eq(b.points[1][2], a); eq(band.summary:GetWidth(), 772 - 60 - 8 - 90 - titleW - 12 - 8)
band:SetActions(nil)

local wide = Btn(760)
band:SetActions({ wide })
eq(band.summary:GetWidth(), 1, "a squeezed summary keeps a width of 1")
band:SetSummary("6 ready now", "2 running")
env.tooltip.shown = false
env.Fire(band.summaryHit, "OnEnter")
ok(env.tooltip.shown, "a fully squeezed summary still shows its text")
env.Fire(band.summaryHit, "OnLeave")
band:SetActions(nil)

local narrow = Btn(500)
band:SetActions({ narrow })
band:SetSummary("A fairly long summary", "with a coded rest")
env.Fire(band.summaryHit, "OnEnter")
ok(env.tooltip.shown, "a really cut summary shows a tooltip")
eq(env.tooltip.lines[1].left, "A fairly long summary" .. SEP .. "with a coded rest")
env.Fire(band.summaryHit, "OnLeave")
band:SetSummary("6 ready now")
env.Fire(band.summaryHit, "OnEnter")
ok(not env.tooltip.shown, "a short summary in the same room is not cut")
band:SetActions(nil)
band:SetSummary("6 ready now", "2 running")

local hit = band.summaryHit
env.tooltip.shown = false
env.Fire(hit, "OnEnter")
ok(not env.tooltip.shown, "nothing cut and no tip shows no tooltip")

local isCut = UI.IsCut
UI.IsCut = function() return true end
env.Fire(hit, "OnEnter")
UI.IsCut = isCut
ok(env.tooltip.shown and env.tooltip.owner == hit, "a cut summary shows a tooltip")
eq(env.tooltip.lines[1].left, "6 ready now" .. SEP .. "2 running", "plain, uncoded full text")
env.Fire(hit, "OnLeave")
ok(not env.tooltip.shown, "the tooltip hides on leave")

band:SetSummary("6 ready now")
UI.IsCut = function() return true end
env.Fire(hit, "OnEnter")
UI.IsCut = isCut
eq(env.tooltip.lines[1].left, "6 ready now", "the plain tooltip follows main only")
env.Fire(hit, "OnLeave")
band:SetSummary("6 ready now", "2 running")

band:SetSummaryTip({ { left = "Library Books", gold = true }, { left = "31 handed in" } })
env.Fire(hit, "OnEnter")
ok(env.tooltip.shown and env.tooltip.owner == hit, "a tip shows without a cut")
eq(#env.tooltip.lines, 2); eq(env.tooltip.lines[1].left, "Library Books"); eq(env.tooltip.lines[2].left, "31 handed in")
env.Fire(hit, "OnLeave")
ok(not env.tooltip.shown)

do
    local huge = Btn(700)
    band:SetActions({ huge })
    ok(band.summaryHit:GetWidth() <= 772 - 700 - 8, "the hit never passes the actions' left edge: " .. band.summaryHit:GetWidth())
    band:SetTitle("A title long enough to be cut in the narrow room")
    ok(band.titleCut, "the title is cut here")
    env.Fire(hit, "OnEnter")
    eq(#env.tooltip.lines, 3, "a cut title adds one line after the given ones")
    eq(env.tooltip.lines[1].left, "Library Books"); eq(env.tooltip.lines[3].left, band.title:GetText())
    local qr = UI.Style.Color("grey")
    eq(env.tooltip.lines[3].r, qr, "as a grey secondary line")
    env.Fire(hit, "OnLeave")
    band:SetActions(nil)
    band:SetTitle("Today")
    ok(not band.titleCut)
end

band:SetSummaryTip(nil)
env.Fire(hit, "OnEnter")
ok(not env.tooltip.shown, "clearing the tip returns to the cut-text behaviour")
UI.IsCut = function() return true end
env.Fire(hit, "OnEnter")
UI.IsCut = isCut
eq(env.tooltip.lines[1].left, "6 ready now" .. SEP .. "2 running")
env.Fire(hit, "OnLeave")

do
    local b2 = UI.TitleBand(page)
    local act = Btn(300)
    b2:SetActions({ act })
    b2:SetTitle(string.rep("T", 120))
    b2:SetSummary("6 ready now")
    local right = 772 - 300 - 8
    ok(b2.title:GetWidth() < UI.TextWidth(b2.title), "a long band title is capped")
    ok(b2.title:GetWidth() + 12 + b2.summary:GetWidth() <= right, "title and summary end before the actions")
    ok(b2.summary:GetWidth() >= 100, "the summary keeps a minimum room: " .. b2.summary:GetWidth())
    env.tooltip.shown = false
    env.Fire(b2.summaryHit, "OnEnter")
    ok(env.tooltip.shown, "a cut band title shows in the summary tooltip")
    ok(env.tooltip.lines[1].left:find(string.rep("T", 120), 1, true), "with the full title")
    b2:SetTitle("Today")
    eq(b2.title:GetWidth(), UI.TextWidth(b2.title), "a short title keeps its width")
    eq(env.tooltip.shown, false, "the setter re-tips: nothing cut now")
    b2:SetSummaryTip({ { left = "Library Books", gold = true }, { left = "31 handed in" } })
    ok(env.tooltip.shown and env.tooltip.lines[1].left == "Library Books", "SetSummaryTip while hovered re-tips")
    b2:SetSummaryTip({ { left = "Library Books", gold = true }, { left = "32 handed in" } })
    eq(env.tooltip.lines[2].left, "32 handed in")
    b2:Hide()
    eq(env.tooltip.shown, false, "hiding the band hides its tooltip")
    eq(b2.summaryHit.hover, false)
    b2:Show()
    b2:SetSummaryTip({ { left = "Again", gold = true }, { left = "x" } })
    eq(env.tooltip.shown, false, "no re-tip after the hover ended")

    ok(type(b2.OnLooksChanged) == "function", "the band re-lays out on a looks change")
    b2:SetSummary("A summary")
    local before = b2.summary:GetWidth()
    b2.title.text = "Today and a much longer title"
    b2:OnLooksChanged()
    ok(b2.summary:GetWidth() < before, "a looks change re-fits the widths")
end
env.Restore()
