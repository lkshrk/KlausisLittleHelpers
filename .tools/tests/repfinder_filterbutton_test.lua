local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
addon("Core/Reputation.lua"); addon("Core/UI.lua"); addon("Core/Theme.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "FilterButton", "Menu" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Features/RepFinder/Logic/Grouping.lua")
for _, f in ipairs({ "Style", "TopFrame", "FilterButton" }) do addon("Features/RepFinder/UI/" .. f .. ".lua") end
local function Anchor(f, point) for _, pt in ipairs(f.points) do if pt[1] == point then return pt end end end

local calls = { filter = {} }
local handlers = { onFilter = function(v) calls.filter[#calls.filter + 1] = v end }
local looks, onLooks = {}, ns.UI.OnLooksChanged
ns.UI.OnLooksChanged = function(fn) if type(fn) == "function" then looks[#looks + 1] = fn end return onLooks(fn) end
local b = ns.RepFinder.UI.FilterButton(UIParent, handlers)
ns.UI.OnLooksChanged = onLooks
local menus = {}
local realDropdown = ns.UI.DropdownMenu
ns.UI.DropdownMenu = function(anchor, items) menus[#menus + 1] = { anchor = anchor, items = items } end
b:SetState("discovered")
eq(b.text, "Show: Discovered")
local minWidth = b.width
env.Fire(b, "OnClick")
local menu = menus[1]
eq(menu.anchor, b); eq(#menu.items, 3, "only the three filters")
local keys = {}
for i, f in ipairs(ns.RepFinderLogic.OVERVIEW_FILTERS) do
    keys[i] = f.key; eq(menu.items[i].text, f.text, "menu follows the filter list")
    eq(menu.items[i].divider, nil); eq(menu.items[i].checked, nil)
end
eq(table.concat(keys, ","), "all,discovered,quests")
eq(menu.items[3].text, "To pick up now", "one term for what can be picked up")
eq(menu.items[1].isActive, false); eq(menu.items[2].isActive, true, "current filter checked"); eq(menu.items[3].isActive, false)
menu.items[3].onClick(); eq(calls.filter[1], "quests")

for _, key in ipairs({ "all", "quests", "discovered" }) do b:SetState(key); eq(b.width, minWidth, "one width for every filter") end
local label = b:GetFontString()
local setText, labelTexts = label.SetText, {}
label.SetText = function(self, t) labelTexts[#labelTexts + 1] = t; return setText(self, t) end
b.measure.GetUnboundedStringWidth = function(self) return #self.text * 8 end
b:SetState("all"); local wide = b.width
eq(wide, 24 + 16 + #"Show: To pick up now" * 8, "fits the widest label")
eq(b.text, "Show: All"); eq(b.measure.shown, false, "the measuring string stays hidden")
eq(table.concat(labelTexts, ","), "Show: All", "the label only ever gets the shown text; measuring never writes it")
label.SetText = nil
label.font, label.fontFromObject = { "Fonts\\EUI.TTF", 13, "" }, false
b:SetState("all"); eq(b.measure.font[1], "Fonts\\EUI.TTF", "the measure uses the label's own font"); eq(b.measure.font[2], 13)
label.font = { "Fonts\\OTHER.TTF", 11, "" }; label.fontFromObject = false
for _, fn in ipairs(looks) do fn() end
eq(b.measure.font[1], "Fonts\\OTHER.TTF", "and follows it after a looks change"); eq(b.measure.font[2], 11)
b:SetState("quests"); eq(b.width, wide)
b.measure.GetUnboundedStringWidth = nil
b:SetState("discovered")
eq(label.width, ns.UI.TextWidth(label), "the label as wide as its text")
eq(label.justifyH, "CENTER", "the label is centred")
local la = Anchor(label, "CENTER"); eq(la[2], b); eq(la[3], "CENTER"); eq(la[4], -8, "centred in the room beside the arrow"); eq(b.arrow:IsShown(), true)
eq(label.wordWrap, false, "and truncates")
env.Fire(b, "OnEnter")
eq(#env.tooltip.lines, 2); eq(env.tooltip.lines[1].left, "Show", "an action tooltip: the verb as a gold title")
ok(env.tooltip.lines[1].r > env.tooltip.lines[1].b, "gold title")
eq(env.tooltip.lines[2].left, "Discovered", "and the filter in grey"); ok(env.tooltip.lines[2].r < 0.9, "grey line")
env.Fire(b, "OnLeave")
label.GetUnboundedStringWidth = function() return 300 end
b.measure.GetUnboundedStringWidth = label.GetUnboundedStringWidth
b:SetState("quests")
ok(b.width < 300, "a long label stops the button at its maximum")
ok(label.width <= b.width - 24, "and truncates inside it")
label.GetUnboundedStringWidth, b.measure.GetUnboundedStringWidth = nil, nil
b:SetState(nil); eq(b.text, "Show: All", "no filter reads All")
ns.UI.DropdownMenu = realDropdown

env.Restore()
