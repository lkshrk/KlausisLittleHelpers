local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local oldEUI = _G.EllesmereUI
local registerSkin
_G.EllesmereUI = { RegisterSkin = function(_, callback) registerSkin = callback end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Button", "Style", "IconButton", "ScrollArea" }) do addon("Core/UI/" .. f .. ".lua") end
addon("Core/ListWindow.lua")
ns.GetSettings = function() return {} end
local UI = ns.UI
local create = UI.Style.Button
local calls = 0
UI.Style.Button = function(...)
    calls = calls + 1
    local button = create(...)
    local label = button:CreateFontString(nil, "OVERLAY")
    label:SetText(button:GetText())
    button.GetFontString = function() return label end
    return button
end
local clicks = 0
local b = ns.CreateWindowButton(UIParent, 84, "Search", function() clicks = clicks + 1 end)
eq(calls, 1, "list helper uses the shared button")
eq(b.template, "UIPanelButtonTemplate"); eq(b.width, 84); eq(b.height, 22)
ok(b.label, "label remains accessible")
b.label:SetText("Cancel"); eq(b.label:GetText(), "Cancel")
b.label:ClearAllPoints(); b.label:SetPoint("LEFT", b, "LEFT", 8, 0)
b:SetText("Search"); eq(b.label.points[1][1], "LEFT", "text changes keep custom anchor")
b:SetSelected(true); eq(b.selected, true); eq(b.pressed, true); ok(b.selectionMark:IsShown(), "selected mode remains visible when skinned")
env.Fire(b, "OnEnter"); env.Fire(b, "OnLeave"); eq(b.selected, true)
b:SetActive(false); eq(b:IsEnabled(), false); eq(b.label.alpha, 0.3)
b:SetActive(true); eq(b:IsEnabled(), true); eq(b.selected, true)
b:SetSelected(false); eq(b.selected, nil); eq(b.pressed, false); eq(b.selectionMark:IsShown(), false)
env.Fire(b, "OnClick"); eq(clicks, 1)
local list = ns.CreateListWindow({ key = "Buttons", title = "Buttons", actions = { { text = "Action", onClick = function() end } } })
list:Build()
ok(list.scrollArea and list.scrollArea.scroll == list.scroll, "list uses the shared scroll area")
local setHeight = list.scrollArea.SetHeight
list.scrollArea.SetHeight = function(area, height)
    setHeight(area, height)
    env.Fire(area, "OnSizeChanged")
end
local entries = {}
for i = 1, 50 do entries[i] = { text = "Row " .. i } end
local priceIcon = { file = "price.png", r = 1, g = 1, b = 1 }
entries[1] = { text = "Option", right = "12g 34s", extra = "3 zones", icon = priceIcon }
local pins = { { text = "Pinned", right = "3g", extra = "25 favor", icon = priceIcon } }
list:SetEntries(entries, nil, pins)
local pin, row = list.pinRows[1], list.rows[1]
eq(pin:GetWidth(), list.scrollArea:ContentWidth(), "pinned price row stays clear of the thumb gutter")
eq(row:GetWidth(), list.scrollArea:ContentWidth(), "scroll price row stays clear of the thumb gutter")
eq(pin.right.points[1][4], row.right.points[1][4], "pinned and scroll prices share a right edge")
eq(pin.extra.points[1][4], row.extra.points[1][4], "pinned and scroll extras share a right edge")
eq(pin.icon.points[1][4] - pin.rightW, row.icon.points[1][4] - row.rightW, "pinned and scroll icons share a column")
eq(list.pinRows[1].parent, list.frame, "pinned rows remain outside scrolling content")
eq(list.rows[1].parent, list.content, "list rows remain in scrolling content")
list.scrollArea:SetScroll(10000)
local oldOffset = list.scrollArea:GetScroll()
ok(oldOffset > 0, "long list scrolls")
env.Fire(list.scroll, "OnMouseWheel", 1)
eq(list.scrollArea:GetScroll(), oldOffset - 40, "wheel scrolls up by one step")
env.Fire(list.scroll, "OnMouseWheel", -1)
eq(list.scrollArea:GetScroll(), oldOffset, "wheel scrolls down by one step")
list:SetFixedHeight(700)
for i = 51, 100 do entries[i] = { text = "Row " .. i } end
list:SetEntries(entries, nil, { { text = "Pinned" } })
eq(list.scrollArea:GetScroll(), oldOffset, "growing content and viewport preserves a valid offset")
ok(list.scrollArea:ContentWidth() < list.width - 16, "scrollbar gutter keeps the thumb outside row content")
eq(list.rows[1]:GetWidth(), list.scrollArea:ContentWidth(), "scroll rows fit inside the scrollbar gutter")
list:SetFixedHeight(nil)
for i = 36, 100 do entries[i] = nil end
list:SetEntries(entries, nil, { { text = "Pinned" } })
ok(list.scrollArea:GetScroll() < oldOffset, "shrinking a still-scrollable list clamps its offset")
list:SetEntries({ { text = "Short" } })
eq(list.scrollArea:GetScroll(), 0, "fitting content resets scroll")
local action = list.buttonFrames[1]
list:SetActionState(1, false, "Unavailable")
env.Fire(action, "OnEnter"); eq(env.tooltip.text, "Unavailable"); eq(env.tooltip.owner, action); eq(env.tooltip.anchor, "ANCHOR_TOP")
env.Fire(action, "OnLeave"); eq(env.tooltip.shown, false)
list:SetActionState(1, false, "Ready")
env.Fire(action, "OnEnter"); eq(env.tooltip.text, "Ready")
env.Fire(action, "OnLeave")
local closeClicks, otherClicks = 0, 0
local headerList = ns.CreateListWindow({ key = "Header", title = "Header", onSettings = function() end,
    buttons = { { text = "Other", onClick = function() otherClicks = otherClicks + 1 end },
        { close = true, onClick = function() closeClicks = closeClicks + 1 end } } })
headerList:Build()
local other = headerList.settings.points[1][2]
local close = other.points[1][2]
eq(close.template, "UIPanelCloseButtonNoScripts", "close falls back before EUI skin arrives")
env.Fire(other, "OnClick"); eq(otherClicks, 1)
env.Fire(close, "OnClick"); eq(closeClicks, 1)
local skinned = {}
action:SetSelected(true)
list:SetEntries({ { text = "Group", header = true }, { text = "Picked", selected = true }, { text = "Plain" } })
local skinAccent, looksChanged = { 0.21, 0.43, 0.65 }, {}
registerSkin({ CloseButton = function(button) skinned[button] = true end,
    Button = function(button) skinned[button] = true end,
    GetAccentColor = function() return skinAccent[1], skinAccent[2], skinAccent[3] end,
    OnLooksChanged = function(fn) looksChanged[#looksChanged + 1] = fn end })
eq(action.selectionMark.colorTexture[1], 0.21, "late skin updates selected accent red")
eq(action.selectionMark.colorTexture[2], 0.43, "late skin updates selected accent green")
eq(action.selectionMark.colorTexture[3], 0.65, "late skin updates selected accent blue")
ok(action.selectionMark:IsShown(), "late skin preserves selection")
skinAccent = { 0.9, 0.3, 0.1 }
for _, fn in ipairs(looksChanged) do fn() end
for i, value in ipairs({ 0.9, 0.3, 0.1 }) do
    eq(action.selectionMark.colorTexture[i], value, "a looks change repaints the selection mark")
    eq(list.rows[1].text.textColor[i], value, "a looks change repaints a list header")
    eq(list.rows[2].sel.colorTexture[i], value, "a looks change repaints a selected row")
end
eq(list.rows[2].sel.colorTexture[4], 0.18, "the selected row keeps its tint alpha")
eq(list.rows[3].text.textColor[1], 1, "a plain row stays white"); eq(list.rows[3].sel:IsShown(), false)
list:SetEntries({ { text = "Plain" }, { text = "Group", header = true }, { text = "Other" } })
for _, fn in ipairs(looksChanged) do fn() end
eq(list.rows[1].text.textColor[2], 1, "a reused row that is no longer a header stays white")
eq(list.rows[2].text.textColor[2], 0.3, "a reused row that became a header follows the accent")
eq(list.rows[2].sel:IsShown(), false, "a reused row that is no longer selected stays unselected")
eq(skinned[close], true, "late skin reaches fallback close")
env.Fire(close, "OnClick"); eq(closeClicks, 2, "close callback survives late skin")
eq(skinned[action], true, "late skin reaches opted-in action")
eq(skinned[b], true, "helper receives late skin")
action:SetSelected(true); eq(action.selected, true)
action:SetActive(false); eq(action.label.alpha, 0.3)
action:SetActive(true); eq(action.selected, true)
env.Fire(action, "OnEnter"); eq(env.tooltip.text, "Ready", "tooltip survives late skin")
env.Fire(action, "OnLeave")
UI.Style.Button = create
_G.EllesmereUI = oldEUI
env.Restore()
