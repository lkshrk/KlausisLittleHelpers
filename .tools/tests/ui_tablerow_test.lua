local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "IconButton", "TableRow" }) do addon("Core/UI/" .. f .. ".lua") end
local UI = ns.UI
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

local function Point(o, point)
    for _, p in ipairs(o.points) do if p[1] == point then return p end end
end
local function Near(a, b) return math.abs(a - b) < 1e-6 end

local clicks = {}
local COLUMNS = {
    { key = "name", flex = true },
    { key = "kind", width = 90, role = "small", color = "grey" },
    { key = "state", width = 20, kind = "tool" },
    { key = "rate", width = 64, align = "RIGHT" },
    { key = "gold", width = 90, align = "RIGHT", color = "green" },
}
local row = UI.TableRow(UIParent, { columns = COLUMNS, onClick = function(_, button) clicks[#clicks + 1] = button end })
eq(row:GetHeight(), UI.Layout.HEADER_H, "one 26 px line"); eq(W.Kind(row), "tableRow", "the walk knows it")
row:SetRowWidth(600)
eq(row:GetWidth(), 600)
row:Set({ iconFile = 1234, cells = { name = { text = "Mooncloth" }, kind = { text = "Tailoring" }, rate = { text = "46%" },
    gold = { text = "9.7g" } } })
local name, kind, rate, gold = row:Cell("name"), row:Cell("kind"), row:Cell("rate"), row:Cell("gold")
eq(row.icon:GetTexture(), 1234); eq(row.icon:GetWidth(), 20); ok(row.icon:IsShown()); eq(Point(row.icon, "CENTER")[4], 16, "the icon 6 px in")
eq(name:GetText(), "Mooncloth"); eq(Point(name, "LEFT")[4], 32, "text starts after the icon")
local gp = Point(gold, "RIGHT")
eq(gp[3], "LEFT"); eq(gp[4], 594, "the last column ends 6 px from the edge"); eq(gold.justifyH, "RIGHT"); eq(gold.width, UI.TextWidth(gold), "as wide as its text, so it ends on the edge whatever the justification")
eq(Point(rate, "RIGHT")[4], 594 - 90 - 8, "columns are 8 px apart"); eq(rate.width, UI.TextWidth(rate))
eq(Point(kind, "LEFT")[4], 594 - 90 - 8 - 64 - 8 - 20 - 8 - 90, "a left column starts at its own x")
local _, nameCol = row:Cell("name")
eq(nameCol.w, 600 - 32 - 6 - (90 + 20 + 64 + 90) - 4 * 8, "the flex column takes the rest")
local function Color(fs) return fs.textColor and fs.textColor[1], fs.textColor and fs.textColor[2], fs.textColor and fs.textColor[3] end
local gr, gg, gb = UI.Style.Color("green")
local r, g, b = Color(gold)
ok(Near(r, gr) and Near(g, gg) and Near(b, gb), "a column's own colour")
local wr = UI.Style.Color("white")
ok(Near((Color(name)), wr), "white by default")

row:Set({ cells = { name = { text = "Rare thing", color = { 0, 0.4, 0.9 } }, kind = { text = "Tailoring", color = { 0.1, 0.2, 0.3 } } }, dim = true })
eq(table.concat(name.textColor, ",", 1, 3), "0,0.4,0.9", "a cell takes a colour as r, g, b")
eq(table.concat(kind.textColor, ",", 1, 3), "0.1,0.2,0.3"); eq(name.textColor[4], 1, "a dimmed row keeps the colour: only the content fades")
row:Set({ cells = { name = { text = "Odd", color = { 1, "x", 0 } }, kind = { text = "Tailoring", color = {} } } })
eq(table.concat(name.textColor, ",", 1, 3), table.concat({ UI.Style.Color("white") }, ",", 1, 3), "a malformed table is the column colour")
eq(table.concat(kind.textColor, ",", 1, 3), table.concat({ UI.Style.Color("grey") }, ",", 1, 3))
row:Set({ cells = { name = { text = "Rare thing", color = { 0, 0.4, 0.9 } } } })
row:Set({ cells = { name = { text = "Felcloth Bag", icon = "upcoming" }, rate = { text = "5%", color = "warn" } } })
eq(table.concat(name.textColor, ",", 1, 3), table.concat({ UI.Style.Color("white") }, ",", 1, 3), "the next Set drops a cell colour")
eq(row.icon:IsShown(), false, "every field is redrawn: no icon"); eq(kind:GetText(), "", "an omitted cell clears"); eq(gold:GetText(), "")
local warn = UI.Style.Color("warn")
ok(Near((Color(rate)), warn), "a cell colour"); ok(nameCol.mark:IsShown(), "an inline icon after the text")
eq(nameCol.mark:GetWidth(), UI.Textures.DOT, "drawn as the plain dot without its art")
local mp = Point(nameCol.mark, "LEFT")
eq(mp[2], name); eq(mp[3], "RIGHT"); eq(mp[4], 4)
row:Set({ cells = { name = { text = "Plain" }, rate = { text = "5%" } } })
eq(nameCol.mark:IsShown(), false); ok(Near((Color(rate)), wr), "the colour is reset by the next Set")

eq(nameCol.hit, nil, "an inline icon without a tip has no hit frame")
local tipCalls = 0
local function IconTip(owner)
    tipCalls = tipCalls + 1
    return owner == row and { { left = "Clock", gold = true }, { left = "Data " .. tipCalls } } or nil
end
row:Set({ cells = { name = { text = "Felcloth Bag", icon = "upcoming", iconTip = IconTip } } })
local hit = nameCol.hit
ok(hit:IsShown() and hit.mouse == true, "a tip makes the inline icon hoverable"); eq(hit:GetWidth(), 12); eq(hit:GetParent(), row)
eq(Point(hit, "CENTER")[2], nameCol.mark, "on the icon")
env.Fire(hit, "OnEnter")
ok(row.hl:IsShown(), "the row wash stays under the icon"); eq(row.toolHover, true)
eq(env.tooltip.lines[1].left, "Clock"); eq(env.tooltip.lines[2].left, "Data 1")
row:Retip()
eq(env.tooltip.lines[2].left, "Data 2", "Retip rebuilds an open icon tooltip")
row:Set({ cells = { name = { text = "Felcloth Bag", icon = "upcoming", iconTip = { { left = "Fixed", gold = true }, { left = "Line" } } } } })
eq(env.tooltip.lines[1].left, "Fixed", "Set under the mouse re-tips, lines or a function")
env.Fire(hit, "OnLeave")
eq(row.hl:IsShown(), false); eq(row.hover, false); eq(env.tooltip.shown, false)
row:Retip()
eq(env.tooltip.shown, false, "Retip does nothing while the icon is not hovered")
env.Fire(hit, "OnEnter")
row:Set({ cells = { name = { text = "Plain" } } })
eq(hit:IsShown(), false, "no icon, no hit frame"); eq(hit.mouse, false); eq(row.hover, false, "and the hover goes with it"); eq(env.tooltip.shown, false)
row:Set({ cells = { name = { text = "Felcloth Bag", iconTip = IconTip } } })
eq(hit:IsShown(), false, "a tip without an icon shows nothing")

local done, stateCol = row:Cell("state")
row:Set({ cells = { name = { text = "Known" }, state = { done = true } } })
ok(done:IsShown(), "the done check"); eq(Point(done, "CENTER")[4], stateCol.x + 10, "centred in its slot")
ok(done:GetWidth() <= UI.Layout.SMALL_ICON, "at the small icon size")
local tool = UI.IconButton(UIParent, { icon = "itemUnknown", size = 16 })
row:SetTool("state", tool)
eq(tool:GetParent(), row); eq(tool:IsShown(), false, "a tool shows only when its cell asks")
row:Set({ cells = { name = { text = "Unknown" }, state = { tool = true } } })
ok(tool:IsShown()); eq(done:IsShown(), false); eq(Point(tool, "CENTER")[4], stateCol.x + 10)
ok(not pcall(row.SetTool, row, "state", tool), "one tool per slot"); ok(not pcall(row.SetTool, row, "name", tool), "only in a tool column")

env.Fire(row, "OnEnter")
ok(row.hl:IsShown(), "the wash"); eq(env.tooltip.shown, false, "no tooltip while nothing is cut")
env.Fire(row, "OnLeave"); eq(row.hl:IsShown(), false)
env.Fire(tool, "OnEnter"); ok(row.hl:IsShown(), "the wash stays under the tool"); eq(row.toolHover, true)
row:Set({ cells = { name = { text = "Unknown" } } })
eq(tool:IsShown(), false); eq(row.hl:IsShown(), false, "a tool that goes away takes its hover with it")
row:Set({ cells = { name = { text = "Unknown" }, state = { tool = true } } })

local long = ("A very long recipe name "):rep(8)
row:Set({ cells = { name = { text = long }, kind = { text = "Tailoring" }, rate = { text = "46%" } } })
ok(row:IsCut("name")); eq(row:IsCut("rate"), false); ok(name.width <= nameCol.w)
env.Fire(row, "OnEnter")
eq(env.tooltip.lines[1].left, long, "cut text shows in full"); ok(env.tooltip.lines[1].r > env.tooltip.lines[1].b, "gold first line")
eq(#env.tooltip.lines, 1, "cells that fit are not repeated")
row:Set({ cells = { name = { text = "Short" }, rate = { text = ("9"):rep(40) } } })
eq(env.tooltip.lines[1].left, "Short", "Set under the mouse shows the new tooltip"); eq(env.tooltip.lines[2].left, ("9"):rep(40))
row:Set({ cells = { name = { text = long } }, tooltip = {} })
eq(env.tooltip.shown, false, "an empty tooltip means the owner shows its own")
row:Set({ cells = { name = { text = "Short" } }, tooltip = function() return { { left = "Title", gold = true }, { left = "Data" } } end })
eq(env.tooltip.lines[2].left, "Data", "tooltip lines or a function")
row:Hide(); env.Fire(row, "OnHide")
eq(row.hover, false); eq(row.hl:IsShown(), false, "hiding clears hover and wash"); eq(env.tooltip.shown, false)
row:Show()

row:ShowColumn("kind", false)
eq(kind:IsShown(), false); eq(nameCol.w, 600 - 32 - 6 - (20 + 64 + 90) - 3 * 8, "a hidden column gives its width to the flex column")
row:Set({ cells = { name = { text = "X" }, kind = { text = "Tailoring" } } })
eq(kind:IsShown(), false, "and stays hidden through Set")
row:ShowColumn("kind", true); ok(kind:IsShown())
row:SetRowWidth(500); eq(Point(gold, "RIGHT")[4], 494, "SetRowWidth lays out again")

local rights = UI.TableRights(COLUMNS)
eq(rights.gold, 6); eq(rights.rate, 6 + 90 + 8); eq(rights.state, 104 + 64 + 8); eq(rights.kind, 176 + 20 + 8)
eq(rights.name, nil, "the flex column and what is left of it have no fixed right edge")
eq(Point(gold, "RIGHT")[4], 500 - rights.gold, "the offsets a header needs match the row"); eq(Point(rate, "RIGHT")[4], 500 - rights.rate)
row:Set({ cells = { name = { text = "Dim" } }, dim = true }); eq(row.content:GetAlpha(), UI.IDLE_ALPHA)
row:Set({ cells = { name = { text = "Dim" } } }); eq(row.content:GetAlpha(), 1)
env.Fire(row, "OnClick", "RightButton"); eq(clicks[1], "RightButton")
ok(not pcall(UI.TableRow, UIParent, { columns = { { key = "a", flex = true }, { key = "b", flex = true } } }), "one flex column")
ok(not pcall(UI.TableRow, UIParent, { columns = { { key = "a" } } }), "a column is flex or has a width")
ok(not pcall(UI.TableRow, UIParent, { columns = { { key = "a", width = 5, role = "title" } } }), "body or small text only")
ok(not pcall(UI.TableRow, UIParent, { columns = { { key = "a", width = 5 }, { key = "a", width = 5 } } }), "keys are unique")
env.Restore()
