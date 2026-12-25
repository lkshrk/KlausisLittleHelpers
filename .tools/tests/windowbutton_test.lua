local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
local oldEUI = _G.EllesmereUI
local registerSkin
_G.EllesmereUI = { RegisterSkin = function(_, callback) registerSkin = callback end }
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Button", "Style", "IconButton", "ScrollArea", "WindowButton" }) do addon("Core/UI/" .. f .. ".lua") end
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
eq(ns.CreateListWindow, nil, "the list window is gone")
eq(ns.ListWindowLayout, nil, "the list window layout is gone")
local clicks = 0
local b = ns.CreateWindowButton(UIParent, 84, "Search", function() clicks = clicks + 1 end)
eq(calls, 1, "window helper uses the shared button")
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
local skinned, accent, looksChanged = {}, { 0.21, 0.43, 0.65 }, {}
b:SetSelected(true)
registerSkin({ Button = function(button) skinned[button] = true end,
    GetAccentColor = function() return accent[1], accent[2], accent[3] end,
    OnLooksChanged = function(fn) looksChanged[#looksChanged + 1] = fn end })
eq(b.selectionMark.colorTexture[1], 0.21, "late skin updates selected accent red")
eq(b.selectionMark.colorTexture[2], 0.43, "late skin updates selected accent green")
eq(b.selectionMark.colorTexture[3], 0.65, "late skin updates selected accent blue")
ok(b.selectionMark:IsShown(), "late skin preserves selection")
accent = { 0.9, 0.3, 0.1 }
for _, fn in ipairs(looksChanged) do fn() end
for i, value in ipairs({ 0.9, 0.3, 0.1 }) do
    eq(b.selectionMark.colorTexture[i], value, "a looks change repaints the selection mark")
end
eq(skinned[b], true, "helper receives late skin")
b:SetActive(false); eq(b.label.alpha, 0.3)
b:SetActive(true); eq(b.selected, true)
local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open()):read("*a")
ok(not toc:find("ListWindow", 1, true), "the TOC names no ListWindow")
ok(toc:find("Core\\UI\\WindowButton.lua", 1, true), "the TOC lists WindowButton")
UI.Style.Button = create
_G.EllesmereUI = oldEUI
env.Restore()
