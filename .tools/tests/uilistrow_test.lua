local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "ListRow", "GroupHeader" }) do addon("Core/UI/" .. f .. ".lua") end
local UI, P = ns.UI, ns.UI.Palette
local function near(a, b, msg) ok(math.abs(a - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end
local function edge(f)
    for _, c in ipairs(f.children) do
        if c.layer == "BORDER" and c.colorTexture then return c.colorTexture end
    end
end
local picked = 0
local row = UI.ListRow(UIParent, { width = 330, onClick = function() picked = picked + 1 end })
eq(row.height, 52); row:SetIcon("questRepeatable"); eq(row.icon.file, "Interface\\GossipFrame\\DailyActiveQuestIcon")
row:SetTitle("Pouches"); eq(row.title.text, "Pouches")
row:SetSub("Needs Friendly", 1, 0.125, 0.125); eq(row.sub.textColor[2], 0.125)
row:SetSelected(true, 0.56, 0.77, 0.42); eq(row.selBg.shown, true)
row:SetSelected(false); eq(row.selBg.shown, false)
row:SetOff(true); eq(row.title.textColor[1], P.text3[1]); env.Fire(row, "OnClick"); eq(picked, 1, "off rows still select")
ok(row.slot and row.slot.width == 38, "right slot")

local r2 = UI.ListRow(UIParent, { width = 330, iconSize = 30, rightWidth = 50, height = 40 })
eq(r2.height, 40); eq(r2.slot.width, 50); eq(r2.icon.width, 30); eq(r2.width, 330)
local r = UI.ListRow(UIParent, { width = 330, onClick = function() picked = picked + 1 end })
near(r.title.textColor[1], P.text[1], "idle title"); near(r.sub.textColor[1], P.text3[1], "idle sub")
near(edge(r)[1], P.lineSoft[1], "idle border"); eq(select(2, r.title:GetFont()), 16, "heading title"); eq(select(2, r.sub:GetFont()), 12, "body sub")
eq(r.title.wordWrap, false)
ok(r.extra and r.extra.kind == "Frame", "extra frame")
eq(r.icon.points[1][1], "LEFT"); eq(r.icon.points[1][4], 6, "icon 6 px in")
env.Fire(r, "OnEnter"); near(edge(r)[1], P.line[1], "hover border")
env.Fire(r, "OnLeave"); near(edge(r)[1], P.lineSoft[1], "leave border")
r:SetSelected(true, 0.56, 0.77, 0.42)
near(r.selBg.colorTexture[1], 0.56, "sel colour"); near(r.selBg.colorTexture[4], ns.UI.SELECTED_ALPHA, "the shared selection alpha")
near(edge(r)[2], 0.77, "sel border colour"); near(edge(r)[4], 0.6, "sel border alpha")
local l1, s1 = r.selBg:GetDrawLayer()
local found
for _, c in ipairs(r.children) do
    if c ~= r.selBg and c.layer == "BACKGROUND" and c.colorTexture and c.colorTexture[1] == P.raise[1] then found = c end
end
ok(found, "raise base exists"); local l0, s0 = found:GetDrawLayer()
eq(l1, "BACKGROUND"); eq(l0, "BACKGROUND"); ok(s1 > s0, "selection tint above the base")
env.Fire(r, "OnEnter"); near(edge(r)[4], 0.6, "hover keeps the selected border"); env.Fire(r, "OnLeave")
r:SetSelected(false); near(edge(r)[1], P.lineSoft[1], "deselect restores the border"); near(edge(r)[4], 1)
r:SetSub("Done", 0.2, 0.4, 0.6); near(r.sub.textColor[3], 0.6)
r:SetOff(true); near(r.title.textColor[1], P.text3[1], "off title"); near(r.sub.textColor[3], 0.6, "explicit sub colour wins over off")
r:SetSub("Needs Friendly", 1, 0.125, 0.125); near(r.sub.textColor[1], 1, "off row shows its reason in red"); near(r.sub.textColor[2], 0.125)
near(r.title.textColor[1], P.text3[1], "title stays grey"); r:SetSub("Done", 0.2, 0.4, 0.6)
local plain = UI.ListRow(UIParent, { width = 330 }); plain:SetSub("x"); plain:SetOff(true); near(plain.sub.textColor[1], P.text3[1], "off sub without colour is grey")
local before = picked; env.Fire(r, "OnClick"); eq(picked, before + 1)
r:SetOff(false); near(r.title.textColor[1], P.text[1], "on title"); near(r.sub.textColor[3], 0.6, "sub keeps its colour")
r:SetSub("Plain"); near(r.sub.textColor[1], P.text3[1], "default sub colour")
r:SetIcon("nope"); r:SetSelected(true, 1, 0, 0); r:SetSelected(false)
ok(UI.ListRow(UIParent), "nil opts")

local fit = UI.ListRow(UIParent, { width = 330 })
fit:SetSub(string.rep("x", 100)); eq(fit.sub.width, 330 - 40 - 50 - 28, "long sub stops before the extra and slot")
ok(40 + fit.sub.width + 8 + fit.extra.width <= 330 - 6 - 38 - 6, "extra stays left of the slot")
fit:SetSub("short"); eq(fit.sub.width, 25, "short sub keeps its width")
eq(fit.extra.points[1][2], fit.sub, "extra follows the sub text")
ok(UI.ListRow(UIParent, {}):SetSub("no width ok") == nil, "no row width does not clamp")
fit:SetSub(string.rep("x", 100)); fit:SetRowWidth(400); eq(fit.width, 400); eq(fit:GetWidth(), 400)
eq(fit.sub.width, 400 - 40 - 50 - 28, "row width change refits the sub")
fit:SetRowWidth(200); eq(fit.sub.width, 200 - 40 - 50 - 28, "narrower row refits too")
fit.sub.GetStringWidth = function(self) return math.min(500, self.width or 500) end
fit:SetRowWidth(400); eq(fit.sub.width, 400 - 40 - 50 - 28, "wider row refits from the unbounded width")
local tipOn = "Blocked"
local tr = UI.ListRow(UIParent, { width = 330, tooltip = function() return tipOn end })
env.Fire(tr, "OnEnter"); eq(env.tooltip.text, "Blocked", "row tooltip"); env.Fire(tr, "OnLeave"); eq(env.tooltip.shown, false)
tipOn = nil; env.Fire(tr, "OnEnter"); eq(env.tooltip.shown, false, "nil tooltip shows nothing"); env.Fire(tr, "OnLeave")
local ts = UI.ListRow(UIParent, { width = 330, tooltip = "Plain tip" }); env.Fire(ts, "OnEnter"); eq(env.tooltip.text, "Plain tip"); env.Fire(ts, "OnLeave")

local states = {}
local g = UI.GroupHeader(UIParent, { width = 330, text = "Repeatable", count = 3, collapsed = true, color = { 0.56, 0.77, 0.42 }, onToggle = function(h, c) states[#states + 1] = c; states.header = h end })
eq(g.label.text, "REPEATABLE (3)"); eq(g.mark.text, "+"); eq(g.height, 26)
near(g.label.textColor[1], P.text3[1], "header idle"); near(g.mark.textColor[2], 0.77, "mark colour")
env.Fire(g, "OnEnter"); near(g.label.textColor[1], P.text[1], "header hover"); env.Fire(g, "OnLeave"); near(g.label.textColor[1], P.text3[1])
env.Fire(g, "OnClick"); eq(states[1], false); eq(g.mark.text, "-"); eq(g:IsCollapsed(), false); eq(states.header, g, "onToggle gets the header")
g:SetCollapsed(true); eq(#states, 1, "SetCollapsed does not call back"); eq(g.mark.text, "+")
g:SetCount(0); eq(g.label.text, "REPEATABLE (0)")
env.Fire(g, "OnEnter"); g:SetCount(2); near(g.label.textColor[1], P.text[1], "repaint keeps hover")
env.Fire(g, "OnLeave")
g:SetText("Daily"); eq(g.label.text, "DAILY (2)", "SetText relabels a pooled header")
env.Fire(g, "OnEnter"); g:SetText("Weekly"); near(g.label.textColor[1], P.text[1], "relabel keeps hover"); env.Fire(g, "OnLeave")
g:SetColor(0.9, 0.1, 0.2); near(g.mark.textColor[1], 0.9, "SetColor repaints the mark"); near(g.mark.textColor[3], 0.2)
near(edge(g.box)[1], 0.9, "SetColor repaints the box"); near(edge(g.box)[4], 0.6)
local dflt = UI.GroupHeader(UIParent, { width = 100, text = "x" }); eq(dflt.label.text, "X (0)"); eq(dflt:IsCollapsed(), false); eq(dflt.mark.text, "-")
ok(UI.GroupHeader(UIParent), "nil opts")
local baseAccent = UI.Accent
local lateHeader = UI.GroupHeader(UIParent, { width = 100, text = "late" })
UI.Accent = function() return 0.3, 0.6, 0.9 end
env.Fire(lateHeader, "OnEnter"); near(lateHeader.mark.textColor[1], 0.3, "header reads the accent at paint time"); near(edge(lateHeader.box)[2], 0.6)
env.Fire(lateHeader, "OnLeave"); UI.Accent = baseAccent

local d = UI.Divider(UIParent, { width = 330, text = "Felwood" }); eq(d.label.text, "FELWOOD"); eq(d.height, 24)
near(d.label.textColor[1], P.text3[1]); d:SetText("Ashenvale"); eq(d.label.text, "ASHENVALE")
ok(UI.Divider(UIParent), "nil opts divider")
env.Restore()
