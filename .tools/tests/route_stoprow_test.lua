local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Grid", "IconButton" }) do addon("Core/UI/" .. f .. ".lua") end
ns.RouteRows = { Tooltip = function() return {} end }
addon("Features/TurnInRoute/RouteStopRow.lua")
local UI = ns.UI

local ctrl = false
_G.IsControlKeyDown = function() return ctrl end
local function Ctrl(on) ctrl = on end
local function TextWidth(fs) return UI.TextWidth(fs) end
local function Lines(title) return { { left = title, gold = true }, { left = "detail" } } end
local function Hover(r) env.Fire(r, "OnEnter") end
local function TipTitle() return env.tooltip.lines[1] and env.tooltip.lines[1].left end

local arrowed, skipped = {}, {}
local page = CreateFrame("Frame")
local row = ns.RouteStopRow(page, {
    onArrow = function(leg) arrowed[#arrowed + 1] = leg end,
    onSkip = function(leg) skipped[#skipped + 1] = leg end,
})
local A, B = { id = "A" }, { id = "B" }
row:SetRowWidth(238)

row:Set({ done = true, icon = "questActive", title = "Salfa", detail = "Winterspring SEP 2 quests", value = "4 min", leg = A })
eq(row.content:GetAlpha(), UI.IDLE_ALPHA); eq(row.number:IsShown(), false); eq(row.doneIcon:IsShown(), true)
row:Click(); eq(#arrowed, 0, "a done row does not point the arrow")
row:Click("RightButton"); eq(#skipped, 0, "nor skip")

row:Set({ number = 3, icon = "questActive", title = "Grazle", detail = "Felwood", leg = B })
eq(row.number:GetText(), "3"); eq(row.doneIcon:IsShown(), false); eq(row.content:GetAlpha(), 1)
local function Is(fs, name) local r, g, b = UI.Style.Color(name); local c = fs.textColor; return c[1] == r and c[2] == g and c[3] == b end
ok(Is(row.number, "grey"), "a stop's number is grey")
ok((row.value:GetText() or "") == "", "no value"); eq(row.bar:IsShown(), false)

row:Set({ number = 3, title = "Grazle", detail = "Felwood", value = "12 min", selected = true, leg = B })
eq(row.bar:IsShown(), true); eq(row.value:GetText(), "12 min")
ok(Is(row.number, "white"), "the arrowed stop's number is white")
eq(row.bar:GetWidth(), 2); eq(row.bar.points[1][4], 0)
eq(row.hl:IsShown(), false, "the arrowed stop has no fill, only its bar"); ok(Is(row.value, "grey"), "a leg's minutes are grey")
Hover(row)
eq(row.hl:IsShown(), true); ok(math.abs(row.hl.colorTexture[4] - UI.HOVER_ALPHA) < 1e-6, "hovered it takes the plain hover wash")
env.Fire(row, "OnLeave")
eq(row.hl:IsShown(), false)
eq(row.icon:IsShown(), false, "an omitted icon is cleared"); eq(row.title.points[1][4], 26, "and the name takes its room")
row:Set({ number = 3, icon = "questActive", title = "Grazle", detail = "Felwood", selected = true, leg = B })
eq(row.icon:IsShown(), true); eq(row.title.points[1][4], 44, "a source icon moves the name right"); eq(row.detail.points[1][4], 44)
row:Set({ number = 3, title = "Grazle", detail = "Felwood", value = "12 min", selected = true, leg = B })
row:Click(); eq(arrowed[1], B); Ctrl(true); row:Click(); Ctrl(false); eq(#arrowed, 2, "Ctrl+click points too"); eq(#skipped, 0)
arrowed[2] = nil
row:Click("RightButton"); eq(skipped[1], B, "a right-click skips")

row:Set({ preview = true, title = "Salt of the Earth", detail = "Quests SEP Felwood" })
eq(row.number:GetText(), "", "a preview has no number"); eq(row.bar:IsShown(), false)
row:Click(); eq(#arrowed, 1, "a preview row does not point the arrow")

Hover(row)
row:Set({ number = 4, title = "Ogtinc", detail = "Azshara", tooltip = Lines("Ogtinc") })
eq(TipTitle(), "Ogtinc", "a redraw keeps the tooltip on the new leg")
row:Set({ number = 4, title = "Ogtinc", detail = "Azshara" })
eq(env.tooltip.shown, false, "a redraw without a tooltip hides it")
env.Fire(row, "OnLeave")

row:Set({ number = 4, title = "Ogtinc", detail = "Azshara", value = "12 min" })
row:SetRowWidth(238)
eq(row:GetWidth(), 238)
ok(row.title:GetWidth() <= 238 - 26 - 6 - 8 - TextWidth(row.value), "the title ends before the value")
eq(row.detail:GetWidth(), 238 - 26 - 6, "line 2 runs under the value to the edge")
row:Set({ number = 4, title = "Ogtinc", detail = "Azshara" })
eq(row.title:GetWidth(), 238 - 26 - 6, "without a value the text runs to the edge")
local tp = row.title.points[1]
eq(tp[1], "TOPLEFT"); eq(tp[4], 26); eq(tp[5], -4)

row:Set({ done = true, title = "x", leg = A })
row:Set({ number = 5, title = "y", leg = B })
eq(row.content:GetAlpha(), 1, "a pooled row drops its dim"); eq(row.doneIcon:IsShown(), false); eq(row.number:IsShown(), true)
eq(row.number:GetText(), "5")

Hover(row); row:Set({ number = 6, title = "z", selected = true, tooltip = Lines("z") })
row:Hide(); eq(env.tooltip.shown, false, "hiding clears the tooltip"); eq(row.hover, false)

row:Set({ number = 8, title = "n", leg = B })
row:Set({ done = true, title = "d", leg = A })
ok((row.number:GetText() or "") == "", "a done row clears its number")

do
    local isCut = UI.IsCut
    local cut = true
    UI.IsCut = function(fs) return cut and fs == row.title end
    row:Set({ number = 9, title = "A long title", detail = "Felwood", leg = B })
    env.Fire(row, "OnEnter")
    eq(TipTitle(), "A long title", "a cut title shows in full"); eq(env.tooltip.lines[2].left, "Felwood")
    cut = false
    row:SetRowWidth(300); eq(env.tooltip.shown, false, "a re-fit that uncuts hides it")
    cut = true
    row:Set({ number = 9, title = "A long title", detail = "Felwood", tooltip = Lines("Given"), leg = B })
    eq(TipTitle(), "Given", "a given tooltip wins")
    row:Set({ done = true, title = "A long title", detail = "Felwood", leg = A })
    eq(TipTitle(), "A long title", "a done row keeps the cut tooltip")
    env.Fire(row, "OnLeave")
    cut = false
    row:Set({ number = 9, title = "Short", detail = "x", leg = B })
    env.Fire(row, "OnEnter"); eq(env.tooltip.shown, false, "nothing cut, nothing shown")
    env.Fire(row, "OnLeave")
    UI.IsCut = isCut
end
