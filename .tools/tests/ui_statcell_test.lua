local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ProgressBar", "StatCell" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI

local page = CreateFrame("Frame")
local function Size(fs) return select(2, fs:GetFont()) end
local function Is(fs, name)
    local r, g, b = UI.Style.Color(name)
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function Pt(fs, x, y)
    local p = fs.points[1]
    eq(p[1], "TOPLEFT"); eq(p[4], x); eq(p[5], y)
end
local function Ticks(bar)
    local n = 0
    for _, t in ipairs(bar.ticks or {}) do if t:IsShown() then n = n + 1 end end
    return n
end

local opened = {}
ns.Hub = { Open = function(...) opened[#opened + 1] = { n = select("#", ...), ... } end }

local cell = UI.StatCell(page, { width = 118, height = 106, first = false })
eq(cell:GetWidth(), 118); eq(cell:GetHeight(), 106)
local rp = cell.rule.points[1]
eq(rp[1], "TOPLEFT"); eq(rp[2], cell); eq(rp[4], -4); eq(rp[5], 0)
eq(cell.rule:GetWidth(), 1); eq(cell.rule:GetHeight(), 106); ok(cell.rule:IsShown())
local rc = cell.rule.colorTexture
local er, eg, eb, ea = UI.RuleColor()
eq(rc[1], er); eq(rc[2], eg); eq(rc[3], eb); eq(rc[4], ea)

local data = { title = "Books", value = "31 / 40", cur = 31, max = 40, ticks = { 0.25, 0.5, 0.625, 0.875 },
    detail = "4 more to next reward", detail2 = "2 found, not handed in", section = "books", target = { quest = 1 } }
cell:SetCell(data)
eq(cell.label:GetText(), "Books"); eq(Size(cell.label), 10); ok(Is(cell.label, "grey")); Pt(cell.label, 10, -8)
eq(cell.value:GetText(), "31 / 40"); eq(Size(cell.value), 16); ok(Is(cell.value, "white")); Pt(cell.value, 10, -22)
ok(cell.bar:IsShown()); eq(cell.bar:GetWidth(), 98); eq(cell.bar:GetHeight(), 6); Pt(cell.bar, 10, -44)
eq(Ticks(cell.bar), 4)
eq(cell.bar.fill:GetWidth(), 98 * 31 / 40, "the fill is cur over max")
eq(cell.bar.ticks[3].points[1][4], 61, "a tick sits at floor(f * width)")
eq(cell.line1:GetText(), "4 more to next reward"); eq(Size(cell.line1), 10); ok(Is(cell.line1, "white")); Pt(cell.line1, 10, -56)
eq(cell.line2:GetText(), "2 found, not handed in"); eq(Size(cell.line2), 10); ok(Is(cell.line2, "grey")); Pt(cell.line2, 10, -70)
for _, fs in ipairs({ cell.label, cell.value, cell.line1, cell.line2 }) do
    eq(fs:GetWidth(), 98); eq(fs.wordWrap, false)
end
ok(not cell.inert)

env.tooltip.shown = false
env.Fire(cell, "OnEnter")
ok(cell.hl:IsShown()); local c = cell.hl.colorTexture
eq(c[1], 1); eq(c[2], 1); eq(c[3], 1); eq(c[4], UI.HOVER_ALPHA)
ok(env.tooltip.shown); eq(#env.tooltip.lines, 4)
local L = env.tooltip.lines
eq(L[1].left, "Books"); eq(L[1].r, (UI.Style.Color("gold")))
eq(L[2].left, "31 / 40"); eq(L[2].r, (UI.Style.Color("white")))
eq(L[3].left, "4 more to next reward"); eq(L[3].r, (UI.Style.Color("white")))
eq(L[4].left, "2 found, not handed in"); eq(L[4].r, (UI.Style.Color("grey")))
env.Fire(cell, "OnLeave")
eq(cell.hl:IsShown(), false); eq(env.tooltip.shown, false, "the tooltip hides on leave")

cell:Click("LeftButton")
eq(#opened, 1); eq(opened[1][1], "books"); eq(opened[1][2].quest, 1)

cell:SetCell({ title = "Books", value = "5", section = "books" })
env.Fire(cell, "OnEnter")
eq(#env.tooltip.lines, 2, "missing lines are omitted")
eq(env.tooltip.lines[1].left, "Books"); eq(env.tooltip.lines[2].left, "5")
env.Fire(cell, "OnLeave")
cell:SetCell({ title = "Books", value = "5", detail2 = "grey only", section = "books" })
env.Fire(cell, "OnEnter")
eq(#env.tooltip.lines, 3); eq(env.tooltip.lines[2].left, "5"); eq(env.tooltip.lines[3].left, "grey only")
env.Fire(cell, "OnLeave")
cell:SetCell({ title = "T", value = "V", detail2 = "d2" })
eq(cell.line1:GetText() or "", ""); eq(cell.line2:GetText(), "d2", "detail2 without detail")

cell:SetCell({ title = "Route", value = "No route" })
eq(cell.label:GetText(), "Route"); eq(cell.value:GetText(), "No route")
eq(cell.bar:IsShown(), false); eq(Ticks(cell.bar), 0, "ticks hide with the bar")
eq(cell.line1:GetText() or "", ""); eq(cell.line2:GetText() or "", "")
ok(cell.inert)
env.tooltip.shown = false
env.Fire(cell, "OnEnter")
eq(cell.hl:IsShown(), false, "no wash on an inert cell"); eq(env.tooltip.shown, false, "no tooltip uncut")
env.Fire(cell, "OnLeave")
cell:Click("LeftButton"); eq(#opened, 1, "an inert click does nothing")

local isCut = UI.IsCut
UI.IsCut = function() return true end
env.Fire(cell, "OnEnter")
ok(env.tooltip.shown); eq(env.tooltip.text:find("Route", 1, true) ~= nil, true); eq(env.tooltip.text:find("No route", 1, true) ~= nil, true)
eq(cell.hl:IsShown(), false)
env.Fire(cell, "OnLeave"); eq(env.tooltip.shown, false)
UI.IsCut = isCut

cell:SetCell(data)
ok(not cell.inert); ok(cell.bar:IsShown()); eq(Ticks(cell.bar), 4); eq(cell.line2:GetText(), "2 found, not handed in")
cell:Click("LeftButton"); eq(#opened, 2, "the link comes back")
cell:SetCell({ title = "X", value = "1", section = "route" })
cell:Click("LeftButton"); eq(opened[3][1], "route"); eq(opened[3][2], nil)
cell:SetCell({ title = "Route", value = "No route" })
cell:SetCell(nil)
eq(cell.label:GetText() or "", ""); eq(cell.value:GetText() or "", ""); ok(cell.inert)

cell:SetCell({ title = "T", value = 7 })
eq(cell.value:GetText(), "7", "a number value")
cell:SetCell({ title = "T", value = "9", valueColor = "green" })
ok(Is(cell.value, "green"))
cell:SetCell({ title = "T", value = "9" })
ok(Is(cell.value, "white"), "the colour resets")
cell:SetCell({ title = "T", value = "9", valueColor = "nonsense" })
ok(Is(cell.value, "white"), "an unknown colour shows white")
cell:SetCell({ title = "T", value = "9", valueColor = 5 })
ok(Is(cell.value, "white"), "a non-string colour shows white")

cell:SetCell({ title = "T", value = "0", cur = 5, max = 0 })
ok(cell.bar:IsShown()); eq(cell.bar.fill:IsShown(), false)
cell:SetCell({ title = "T", value = "0", cur = 50, max = 40 })
ok(cell.bar.fill:GetWidth() <= cell.bar:GetWidth()); eq(cell.bar.fill:GetWidth(), 98)
cell:SetCell({ title = "T", value = "0", cur = 5, max = 10, ticks = "bad" })
eq(Ticks(cell.bar), 0)
cell:SetCell({ title = "T", value = "0", cur = 5 })
eq(cell.bar:IsShown(), false, "cur without max hides the bar")

ns.Hub = nil
cell:SetCell({ title = "T", value = "1", section = "books" })
ok(pcall(cell.Click, cell, "LeftButton"), "a missing hub does not error")
ns.Hub = {}
ok(pcall(cell.Click, cell, "LeftButton"), "a hub without Open does not error")

env.Fire(cell, "OnEnter")
cell:SetCell({ title = "T", value = "1" })
eq(cell.hl:IsShown(), false, "going inert while hovered clears the wash")
env.Fire(cell, "OnLeave")

local first = UI.StatCell(page, { width = 118, height = 106, first = true })
eq(first.rule:IsShown(), false)
local plain = UI.StatCell(page, { width = 118, height = 106 })
ok(plain.rule:IsShown(), "default is not first")

UI.Skinned = function() return true end
UI.Accent = function() return 0.1, 0.2, 0.3 end
cell:OnLooksChanged()
rc = cell.rule.colorTexture
eq(rc[1], 0.1); eq(rc[4], UI.RULE_ALPHA)
cell:SetCell(data)
cell:SetCell({ title = "Books", value = "1", cur = 1, max = 2, ticks = { 0.1, 0.9 } })
eq(Ticks(cell.bar), 2, "fewer ticks hide the rest")
cell:SetCell({ title = "Books", value = "1", cur = 1, max = 2 })
eq(Ticks(cell.bar), 0)

cell:SetCell({ section = "books" })
env.tooltip.shown = false
env.Fire(cell, "OnEnter")
eq(env.tooltip.shown, false, "a linked cell with no white line shows no gold-only tooltip")
ok(cell.hl:IsShown())
env.Fire(cell, "OnLeave")
cell:SetCell({ title = "Books", section = "books" })
env.Fire(cell, "OnEnter"); eq(env.tooltip.shown, false)
env.Fire(cell, "OnLeave")

cell:SetCell(data)
env.Fire(cell, "OnEnter"); ok(cell.hl:IsShown())
env.Fire(cell, "OnHide")
eq(cell.hl:IsShown(), false, "hiding clears the wash"); eq(env.tooltip.shown, false, "and the tooltip")
cell:SetCell(data)
eq(cell.hl:IsShown(), false, "a later SetCell does not paint a stale hover")
env.Fire(cell, "OnLeave")

env.Fire(cell, "OnEnter")
cell:SetCell({ title = "Route stop", value = "No route", detail2 = "Plan one on Route", tip = "Nothing new to add to the route.", section = "route" })
eq(cell.line2:GetText(), "Plan one on Route", "the tip is not drawn in the cell")
L = env.tooltip.lines
eq(#L, 4); eq(L[3].left, "Plan one on Route"); eq(L[4].left, "Nothing new to add to the route."); eq(L[4].r, (UI.Style.Color("grey")))
cell:SetCell({ title = "Other", value = "9", detail = "fresh", section = "route" })
eq(#env.tooltip.lines, 3, "a cell without a tip drops it")
eq(env.tooltip.lines[1].left, "Other"); eq(env.tooltip.lines[2].left, "9"); eq(env.tooltip.lines[3].left, "fresh")
ok(cell.hl:IsShown())
cell:SetCell({ title = "Route", value = "No route" })
eq(env.tooltip.shown, false, "linked to inert drops the tooltip"); eq(cell.hl:IsShown(), false)
cell:SetCell(data)
ok(env.tooltip.shown, "inert to linked shows it"); eq(env.tooltip.lines[1].left, "Books"); ok(cell.hl:IsShown())
cell:SetCell({ title = "Route", value = "No route" })
UI.IsCut = function() return true end
cell:SetCell({ title = "Route", value = "No route", detail = "more" })
ok(env.tooltip.shown, "inert and cut: the plain tooltip")
eq(env.tooltip.text, "Route\nNo route\nmore")
UI.IsCut = isCut
cell:SetCell({ title = "Route", value = "No route" })
eq(env.tooltip.shown, false, "no longer cut: gone")
env.Fire(cell, "OnLeave")
env.Restore()
