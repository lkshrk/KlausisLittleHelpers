local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Grid", "ScrollArea", "EmptyState", "Button", "IconButton",
    "ZoneHeader", "ProgressBar", "StatCell", "Panel" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local L = UI.Layout

local page = CreateFrame("Frame")
page:SetSize(800, 470)
local function Row(h) local f = CreateFrame("Frame", nil, page); f:SetHeight(h); return f end
local function Size(fs) return select(2, fs:GetFont()) end
local function Is(fs, name)
    local r, g, b = UI.Style.Color(name)
    return fs.textColor[1] == r and fs.textColor[2] == g and fs.textColor[3] == b
end
local function Gold(fs) return Is(fs, "gold") end
local function Grey(fs) return Is(fs, "grey") end

local p = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Ready now", count = "6", scroll = true })
eq(p:GetWidth(), 382); eq(p:GetHeight(), 272); eq(p.gridSlot[2], 6)
local c = p.fill.colorTexture; eq(c[1], UI.Palette.raise[1]); eq(c[4], UI.TILE_ALPHA)
eq(p.header:GetHeight(), 26); eq(p.header:GetWidth(), 382)
eq(p.title.points[1][4], 10); eq(Size(p.title), 12); ok(Gold(p.title)); ok(Grey(p.count))
p:SetCount("7", "green"); local gr, gg = UI.Style.Color("green"); eq(p.count.textColor[1], gr); eq(p.count.textColor[2], gg)
p:SetCount("8"); ok(Grey(p.count), "the colour resets to grey"); ok(not pcall(p.SetCount, p, "9", "nosuchcolour"), "an unknown colour name asserts")
p:SetCount("6")
eq(p.title:GetText(), "Ready now"); eq(p.count:GetText(), "6"); eq(Size(p.count), 12)
eq(p.count.points[1][2], p.title); eq(p.count.points[1][4], 6)
do
    local hp = UI.Panel(page, { slot = { 0, 6, 0, 2 }, title = "Ready now", count = "6", note = "kept" })
    eq(hp.titleHit:GetWidth(), hp.title:GetWidth() + 6 + hp.count:GetWidth() + 8 + hp.note:GetWidth())
    hp:SetNote(nil); eq(hp.titleHit:GetWidth(), hp.title:GetWidth() + 6 + hp.count:GetWidth())
    eq(hp.titleHit:GetHeight(), 26)
end
eq(p.rule:GetHeight(), 1); eq(p.rule.points[1][5], -25)
eq(p.rule.points[2][1], "TOPRIGHT"); eq(p.rule.points[2][5], -25)
eq(p.footer, nil, "no footer unless asked for")
eq(p:BodyWidth(), 368); eq(p:BodyHeight(), 246)
eq(p.body.points[1][5], -26)
eq(p:Body(), p.area.content)
local rows = {} for i = 1, 7 do rows[i] = Row(36) end
eq(p:Stack(rows), 7 * 36 + 6 * 4); eq(rows[1].points[1][4], 0); eq(rows[1].points[1][5], 0); eq(rows[2].points[1][5], -40)
eq(rows[1]:GetWidth(), 368)
ok(p.area.thumb:IsShown(), "7 rows overflow 246 px and scroll")
eq(p.area.contentHeight, 7 * 36 + 6 * 4)

local tall = UI.Panel(page, { slot = { 8, 4, 0, 6 }, title = "Stops", footer = true, scroll = true })
eq(tall:BodyHeight(), 360); local nine = {} for i = 1, 9 do nine[i] = Row(36) end
eq(tall:Stack(nine), 9 * 36 + 8 * 4, "nine rows stack to 356 px")
eq(tall.area.thumb:IsShown(), false, "nine rows fit a 6-track panel with a footer")
eq(tall.footer:GetHeight(), 26); eq(tall.footerRule:GetHeight(), 1)
eq(tall.footerRule.points[1][1], "TOPLEFT"); eq(tall.footerRule.points[1][2], tall.footer)
eq(tall.body:GetHeight(), 360); eq(tall.area:GetHeight(), 360)
eq(tall.footer.points[1][1], "BOTTOMLEFT")
eq(Size(tall.footerText), 10); ok(Grey(tall.footerText))
eq(tall.footerText.points[1][4], 10)
tall:SetFooter("6 stops left out", "warn")
eq(tall.footerText.textColor[1], select(1, UI.Style.Color("warn"))); eq(tall.footerText:GetText(), "6 stops left out")
tall:SetFooter("plain"); ok(Grey(tall.footerText), "the default footer colour is grey")

local flat = UI.Panel(page, { slot = { 6, 6, 0, 2 }, title = "Market" }); eq(flat:BodyWidth(), 370)
eq(flat.area, nil); eq(flat:Body(), flat.body); eq(flat:BodyHeight(), flat:GetHeight() - 26)
local r1 = Row(26); eq(flat:Stack({ r1 }), 26); eq(r1.points[1][4], 6, "non-scroll rows sit at INSET")
eq(r1:GetWidth(), 370)
local a, b = UI.IconButton(page, { size = 16, icon = "add" }), UI.IconButton(page, { size = 16, icon = "reset" })
flat:AddTool("a", a); flat:AddTool("b", b)
eq(a:GetParent(), flat.header, "tools move into the header")
eq(a.points[1][1], "RIGHT"); eq(a.points[1][2], flat.header); eq(a.points[1][4], -10)
eq(b.points[1][2], a); eq(b.points[1][3], "LEFT"); eq(b.points[1][4], -4)
flat:ShowTool("a", false); eq(a:IsShown(), false); eq(b.points[1][4], -10); eq(b.points[1][2], flat.header)
flat:ShowTool("a", true); ok(a:IsShown()); eq(b.points[1][2], a)
flat:AddTool("c", UI.IconButton(page, { size = 16, icon = "skip" }))
ok(not pcall(flat.AddTool, flat, "d", UI.IconButton(page, { size = 16, icon = "add" })), "a fourth tool asserts")

flat:SetEmpty({ heading = "No prices yet." }); ok(flat.empty:IsShown()); eq(flat.body:IsShown(), false); ok(flat.empty:GetWidth() <= 370)
eq(flat.empty.points[1][1], "CENTER"); eq(flat.empty.points[1][2], flat.body)
flat:SetEmpty(nil); eq(flat.empty:IsShown(), false); ok(flat.body:IsShown())
do
    local cols = UI.Panel(page, { slot = { 0, 6, 0, 4 }, title = "Add", scroll = true })
    local six = {} for i = 1, 6 do six[i] = Row(26) end
    eq(cols:Stack(six, { columns = 2 }), 3 * 26 + 2 * 4, "two columns of three")
    local cw = math.floor((368 - 8) / 2)
    eq(six[1]:GetWidth(), cw); eq(six[2]:GetWidth(), cw)
    eq(six[1].points[1][4], 0); eq(six[2].points[1][4], cw + 8, "row-major: the second frame starts column 2")
    eq(six[3].points[1][4], 0); eq(six[3].points[1][5], -30); eq(six[4].points[1][5], -30)
    eq(six[6].points[1][5], -60)
    eq(cols.area.contentHeight, 86)
    local zh2 = UI.ZoneHeader(page)
    local a1, b1, a2 = Row(36), Row(26), Row(36)
    eq(cols:Stack({ a1, b1, zh2, Row(26) }, { columns = 2 }), 36 + L.GROUP_GAP + 26, "each column keeps its own gaps")
    eq(zh2.points[1][5], -(36 + L.GROUP_GAP)); eq(zh2.points[1][4], 0)
    eq(cols:Stack({ a1, b1, a2 }, { columns = 2 }), 36 + 4 + 36, "the tallest column")
    eq(#cols.rows, 3); eq(cols.columns, 2)
    eq(cols:Stack({ a1 }), 36); eq(cols.columns, 1); eq(a1:GetWidth(), 368)

    local label = Row(12)
    label.stackX = L.LABEL_X - UI.Grid.INSET
    cols:Stack({ label, a1 })
    eq(label.points[1][4], L.LABEL_X - UI.Grid.INSET, "stackX indents a frame")
    eq(label:GetWidth(), 368 - (L.LABEL_X - UI.Grid.INSET), "and keeps it inside the body")
    eq(a1.points[1][4], 0)

    local stray = CreateFrame("Frame", nil, cols)
    stray:SetHeight(26)
    cols:Stack({ stray })
    eq(stray:GetParent(), cols:Body(), "Stack re-parents a frame to the body")
    local flat2 = UI.Panel(page, { slot = { 6, 6, 0, 2 }, title = "Flat" })
    local f2 = CreateFrame("Frame", nil, page); f2:SetHeight(20)
    flat2:Stack({ f2 })
    eq(f2:GetParent(), flat2.body); eq(f2.points[1][4], UI.Grid.INSET)

    local prog = UI.Panel(page, { slot = { 0, 6, 4, 2 }, title = "Progress" })
    local cells = {} for i = 1, 3 do cells[i] = UI.StatCell(page) end
    prog:Cells(cells)
    local w3 = math.floor((prog:BodyWidth() - 2 * UI.Grid.GUTTER) / 3)
    for i, cell in ipairs(cells) do
        eq(cell:GetParent(), prog:Body())
        eq(cell:GetWidth(), w3); eq(cell:GetHeight(), prog:BodyHeight())
        eq(cell.points[1][4], UI.Grid.INSET + (i - 1) * (w3 + UI.Grid.GUTTER)); eq(cell.points[1][5], 0)
        eq(cell.rule:IsShown(), i ~= 1, "only the first cell has no rule")
        eq(cell.label:GetWidth(), w3 - 2 * L.LABEL_X)
        eq(cell.bar:GetWidth(), w3 - 2 * L.LABEL_X)
    end
    eq(w3, 118)
    prog:Cells({ cells[2], cells[3] })
    eq(cells[1]:IsShown(), false, "a dropped cell hides")
    eq(cells[2].rule:IsShown(), false, "the new first cell drops its rule")
    eq(cells[2]:GetWidth(), math.floor((370 - 8) / 2))
end
env.Restore()
