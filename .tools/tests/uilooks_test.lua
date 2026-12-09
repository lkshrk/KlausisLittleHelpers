local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local register
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Menu", "Button", "IconButton", "ProgressBar", "GroupHeader",
    "RequirementLine", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/ListWindow.lua")
ns.GetSettings = function() return {} end
local UI = ns.UI

local accent = { 0.1, 0.2, 0.3 }
local looksFns, subscribed = {}, 0
local order = {}
local panels, panelOpts = {}, {}
local function Facade(withLooks)
    local S = {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        Panel = function(f, o) panels[f] = (panels[f] or 0) + 1; panelOpts[f] = o; order[#order + 1] = "panel" end,
        Button = function() end,
        ApplyBarFill = function() end,
    }
    if withLooks then
        S.OnLooksChanged = function(fn) subscribed = subscribed + 1; looksFns[#looksFns + 1] = fn end
    end
    return S
end
local function FireLooks()
    for _, fn in ipairs(looksFns) do fn() end
end
local function near(a, b, msg) ok(math.abs((a or -1) - b) < 1e-6, (msg or "near") .. ": " .. tostring(a) .. " vs " .. tostring(b)) end
local function sameAccent(c, msg)
    for i = 1, 3 do near(c and c[i], accent[i], msg) end
end

local calls = 0
local function Listener() calls = calls + 1; order[#order + 1] = "looks" end
UI.OnLooksChanged(Listener)
UI.OnLooksChanged(Listener)
local target = { hits = 0 }
function target:OnLooksChanged() self.hits = self.hits + 1 end
UI.OnLooksChanged(target)
UI.OnLooksChanged(target)
eq(calls, 0, "nothing fires before the skin registers")

local panel = CreateFrame("Frame")
UI.SkinPanel(panel)
UI.SkinPanel(panel)
local other = CreateFrame("Frame")
UI.SkinPanel(other)
UI.SkinInset(other)
local optioned = CreateFrame("Frame")
UI.SkinPanel(optioned, { inset = 2 })
UI.SkinPanel(optioned, { inset = 4 })

local bar = UI.ProgressBar(UIParent, { width = 100 }); bar:SetValue(1, 2)
local tinted = UI.ProgressBar(UIParent, { width = 100, color = { 0.9, 0.8, 0.7 } }); tinted:SetValue(1, 2)
local icon = UI.IconButton(UIParent, { icon = "info" }); icon:SetPressed(true)
local header = UI.GroupHeader(UIParent, { text = "Later", count = 2 })
local plainLine = UI.RequirementLine(UIParent, { width = 200 }); plainLine:Set("Quest", true)
local primary = UI.Button(UIParent, { text = "Go", variant = "primary" })
local pressed = UI.Button(UIParent, { text = "Tab" }); pressed:SetPressed(true)
local accentText = UI.Style.Text(UIParent, "body", "accent")

register(Facade(true))
eq(subscribed, 1, "subscribes to the facade once")
eq(calls, 1, "listeners run once when the skin registers")
eq(target.hits, 1, "a target registered twice runs once")
local lastPanel, firstLooks = 0, nil
for i, what in ipairs(order) do
    if what == "panel" then lastPanel = i elseif what == "looks" and not firstLooks then firstLooks = i end
end
ok(firstLooks and lastPanel > 0 and firstLooks > lastPanel, "every queued frame is skinned before the first listener runs")
eq(panels[optioned], 1, "a frame queued twice with options is skinned once")
eq(panelOpts[optioned] and panelOpts[optioned].inset, 2, "the first options win, as with EUI's own skinned-once primitives")
eq(panels[panel], 1, "a frame skinned twice before the skin arrives is skinned once")
eq(panels[other], 1, "other frames and kinds still apply")

accent = { 0.6, 0.5, 0.4 }
FireLooks()
eq(calls, 2, "a looks change runs each listener once")
eq(target.hits, 2)
sameAccent(bar.fill.colorTexture, "progress bar fill follows the accent")
near(tinted.fill.colorTexture[1], 0.9, "a coloured progress bar keeps its colour")
sameAccent(icon.icon.vertexColor, "pressed icon button follows the accent")
sameAccent(header.mark.textColor, "group header mark follows the accent")
local boxEdge
for _, c in ipairs(header.box.children) do if c.layer == "BORDER" then boxEdge = c end end
sameAccent(boxEdge and boxEdge.colorTexture, "group header box border follows the accent")
near(plainLine.text.textColor[1], 1, "an idle requirement line stays white"); near(plainLine.text.textColor[2], 1)
sameAccent(primary.bg.colorTexture, "primary button follows the accent")
sameAccent(pressed.label.textColor, "pressed button label follows the accent")
sameAccent(accentText.textColor, "accent text follows the accent")

local later = UI.ProgressBar(UIParent, { width = 50 }); later:SetValue(1, 1)
accent = { 0.3, 0.9, 0.2 }
FireLooks()
sameAccent(later.fill.colorTexture, "a bar created after the skin follows later changes")
eq(calls, 3)

local list = ns.CreateListWindow({ key = "Looks", title = "Looks" })
local entries = { { text = "Group", header = true }, { text = "Picked", selected = true }, { text = "Plain" } }
local reads = 0
local liveAccent = UI.Accent
UI.Accent = function() reads = reads + 1; return liveAccent() end
local function ReadsPerChange()
    reads = 0
    FireLooks()
    return reads
end
list:SetEntries(entries)
local before = ReadsPerChange()
ok(before > 0, "a looks change reads the accent")
for _ = 1, 3 do
    list:SetEntries(entries)
    bar:SetValue(1, 3); icon:SetPressed(true); header:SetCount(4)
    primary:SetText("Go"); pressed:SetPressed(true)
    UI.Style.SetText(accentText, "body", "accent")
end
eq(ReadsPerChange(), before, "redraws and reused rows add no listeners")
local runs = {}
for i = 1, 2 do
    local row = list.rows[i]
    local paint = row.OnLooksChanged
    row.OnLooksChanged = function(self) runs[i] = (runs[i] or 0) + 1; paint(self) end
end
local barPaint = bar.OnLooksChanged
bar.OnLooksChanged = function(self) runs.bar = (runs.bar or 0) + 1; barPaint(self) end
list:SetEntries(entries); list:SetEntries(entries)
FireLooks()
eq(runs[1], 1, "a reused header row repaints once per looks change")
eq(runs[2], 1, "a reused selected row repaints once per looks change")
eq(runs.bar, 1, "a redrawn bar repaints once per looks change")
UI.Accent = liveAccent

local menuItems = { { text = "One", isActive = true }, { text = "Two" } }
local anchor = CreateFrame("Button", nil, UIParent); anchor:SetSize(150, 20)
UI.DropdownMenu(anchor, menuItems)
local menu
for _, c in ipairs(UIParent.children) do if c.buttons then menu = c end end
ok(menu and menu:IsShown(), "the fallback menu opens")
accent = { 0.7, 0.1, 0.9 }
FireLooks()
sameAccent(menu.buttons[1].text.textColor, "the open menu's active entry follows the accent")
sameAccent(menu.buttons[1].check.vertexColor, "the radio check takes the accent too")
near(menu.buttons[2].text.textColor[1], 1, "other entries stay white")
UI.DropdownMenu(anchor, menuItems)
UI.DropdownMenu(anchor, { { text = "One", isActive = true }, { text = "Hide", checked = true } })
sameAccent(menu.buttons[2].check.vertexColor, "the check takes the accent while skinned")
accent = { 0.3, 0.8, 0.2 }
FireLooks()
sameAccent(menu.buttons[2].check.vertexColor, "and follows it on a looks change")
local menuHover
for _, c in ipairs(menu.buttons[1].children) do if c.layer == "HIGHLIGHT" then menuHover = c end end
near(menuHover.colorTexture[4], UI.HOVER_ALPHA, "menu rows use the shared hover wash")
UI.CloseMenus()
UI.DropdownMenu(anchor, { { text = "One", isActive = true }, { divider = true }, { text = "Hide", checked = false } })
sameAccent(menu.buttons[2].rule.colorTexture, "the menu divider takes the accent while skinned")
near(menu.buttons[2].rule.colorTexture[4], 0.5, "at 0.5 like the header rules")
UI.CloseMenus()

_G.EllesmereUI = nil
env.Restore()

env = F.Install()
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
ns.UI = nil
addon("Core/UI.lua"); addon("Core/Skin.lua")
local fired = 0
ns.UI.OnLooksChanged(function() fired = fired + 1 end)
register({ GetAccentColor = function() return 0, 0, 0 end })
eq(fired, 1, "a facade without OnLooksChanged still fires once at registration")
_G.EllesmereUI = nil
env.Restore()

env = F.Install()
_G.EllesmereUI = { RegisterSkin = function(_, fn) register = fn end }
ns.UI = nil
addon("Core/UI.lua"); addon("Core/Skin.lua")
local reported, after = {}, 0
local savedHandler = rawget(_G, "geterrorhandler")
_G.geterrorhandler = function() return function(err) reported[#reported + 1] = err end end
ns.UI.OnLooksChanged(function() error("broken listener") end)
local brokenTarget = { OnLooksChanged = function() error("broken target") end }
ns.UI.OnLooksChanged(brokenTarget)
ns.UI.OnLooksChanged(function() after = after + 1 end)
local isolated = {}
register({ GetAccentColor = function() return 0, 0, 0 end, OnLooksChanged = function(fn) isolated[#isolated + 1] = fn end })
eq(after, 1, "a failing listener does not stop the others at registration")
eq(#reported, 2, "each failure goes to the error handler")
ok(tostring(reported[1]):find("broken listener", 1, true), "the handler receives the error")
isolated[1]()
eq(after, 2, "a failing listener does not stop the others on a looks change")
eq(#reported, 4)
ok(brokenTarget.OnLooksChanged, "the target lives to the end of the block")
_G.geterrorhandler = savedHandler
_G.EllesmereUI = nil
env.Restore()

env = F.Install()
ns.UI = nil
addon("Core/UI.lua"); addon("Core/Skin.lua")
local never = 0
ns.UI.OnLooksChanged(function() never = never + 1 end)
eq(never, 0, "without EUI nothing fires")
env.Restore()
