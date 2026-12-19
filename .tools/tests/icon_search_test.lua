addon("Data/IconNames.lua")
addon("Data/IconSearchLower.lua")
addon("Data/IconVisualTags.lua")
addon("Features/IconSearch/Index.lua")
local S = ns.IconSearch
local icons = { 132089, 132090, 132089, "INTERFACE\\ICONS\\ABILITY_AMBUSH", "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK", 123 }
local provider = {
    GetNumIcons = function() return #icons end,
    GetIconByIndex = function(_, i) return icons[i] end,
}
local names = {}
S.Add(names, 132089, "Hidden Strike")
S.Add(names, 132090, "Strike")
eq(S.Query("  STRIKE  "), "strike")
eq(S.Query("\195\129BC"), "\195\161bc")
S.Add(names, 132089, "\195\129rbol")
eq(#S.Filter(provider, "\195\161rbol", names), 1)
local tag = ns.IconVisualTags[123]
ns.IconVisualTags[123] = "green tattered cloth"
eq(#S.Filter(provider, "red green", {}), 0)
ns.IconVisualTags[123] = tag
eq(#S.Filter(provider, "strike", names), 2)
eq(#S.Filter(provider, "ambush", names), 1)
eq(#S.Filter(provider, "questionmark", names), 1)
eq(#S.Filter(provider, "[", names), 0)
local tagged = 0
for _ in pairs(ns.IconVisualTags) do tagged = tagged + 1 end
eq(tagged, 33220, "visual catalog coverage")
local named = 0
for _ in pairs(ns.IconNames) do named = named + 1 end
eq(named, 33316, "picker icon catalog")
ok(ns.IconNames[134400] ~= nil, "question mark named")
local retailTags = ns.IconVisualTags[135794]
ns.IS_FOREVER = true
addon("Data/IconVisualTags.lua")
ok(ns.IconVisualTags[135794] ~= retailTags, "edition-specific visual tags")
ns.IS_FOREVER = false
addon("Data/IconVisualTags.lua")
eq(ns.IconVisualTags[135794], retailTags)
eq(S.Filter(provider, "purple mask", {})[1], 132089)
eq(S.Filter(provider, "mask purple", {})[1], 132089)
eq(#S.Filter(provider, "purple nonexistent", {}), 0)
eq(S.Key("132089"), 132089)
eq(S.Key("INTERFACE\\ICONS\\ABILITY_AMBUSH"), 132089)
local catalogIcons = { 134414, 135349, 135812, 135846 }
local catalogProvider = {
    GetNumIcons = function() return #catalogIcons end,
    GetIconByIndex = function(_, i) return catalogIcons[i] end,
}
for _, forever in ipairs({ false, true }) do
    ns.IS_FOREVER = forever
    ns.IconDisplayNames = nil
    addon("Data/IconDisplayNamesRetail.lua")
    local retail = ns.IconDisplayNames
    addon("Data/IconDisplayNamesForever.lua")
    if forever then ok(retail == nil and ns.IconDisplayNames ~= nil)
    else eq(ns.IconDisplayNames, retail) end
    local count = 0
    for _ in pairs(ns.IconDisplayNames) do count = count + 1 end
    ok(count > (forever and 4000 or 25000))
    eq(S.Filter(catalogProvider, "hearthstone", {})[1], 134414)
    eq(S.Filter(catalogProvider, "thunderfury, blessed blade", {})[1], 135349)
    eq(S.Filter(catalogProvider, "fireball", {})[1], 135812)
    eq(S.Filter(catalogProvider, "frostbolt", {})[1], 135846)
end
ns.IconDisplayNames = { [132089] = "first\000second" }
eq(#S.Filter(provider, "firstsecond", {}), 0)
eq(#S.Filter(provider, "second", {}), 1)
ns.IconDisplayNames = nil
local spec
ns.RegisterFeature = function(s) spec = s end
addon("Features/IconSearch/IconSearch.lua")
ok(spec.alwaysOn)
local mixin = { OnShow = function() end, OnHide = function() end }
_G.IconSelectorPopupFrameTemplateMixin = mixin
_G.hooksecurefunc = function(obj, key, fn)
    local old = obj[key]
    obj[key] = function(...) old(...); fn(...) end
end
local box, host, skinned, replaced
local function noop() end
ns.UI = {
    SkinButton = function(f) skinned = f end,
    SkinReplaces = function(f, ...) eq(f, host); replaced = { ... } end,
    SkinFont = noop,
    Style = { SetText = noop },
    Textures = { Asset = function() return 134400 end },
}
addon("Core/UI/SearchBox.lua")
_G.CreateFrame = function(kind)
    if kind == "Button" then
        host = { SetSize = noop, SetPoint = noop, SetScript = noop, SetShown = noop, Show = noop, Hide = noop }
        return host
    end
    local scripts = {}
    box = { Left = {}, Middle = {}, Right = {}, SetSize = noop, SetPoint = noop, SetAutoFocus = noop, ClearFocus = noop,
        SetShown = noop, Show = noop, Hide = noop, HookScript = function(_, k, fn) scripts[k] = fn end,
        GetText = function(self) return self.text end,
        SetText = function(self, text) self.text = text; scripts.OnTextChanged() end,
    }
    return box
end
icons = { "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK", 132089, 132090, 123 }
provider.SetIconTypes = function() end
provider.GetIndexOfIcon = function(_, icon) for i, v in ipairs(icons) do if v == icon then return i end end end
local native = provider.GetNumIcons
local frame = { BorderBox = { IconTypeDropdown = { GetHeight = function() return 24 end } }, IconSelector = { HookScript = noop, IsShown = function() return true end,
    SetSelectionsDataProvider = noop, UpdateSelections = noop, ScrollToSelectedIndex = noop }, iconDataProvider = provider, ReevaluateSelectedIcon = noop,
    GetSelectedIndex = function() return nil end }
_G.C_Timer = { After = function(_, fn) fn() end }
spec.enable()
mixin.OnShow(frame)
eq(skinned, host)
eq(#replaced, 3)
eq(replaced[1], box.Left)
box:SetText("ambush")
eq(provider:GetNumIcons(), 2)
eq(provider:GetIconByIndex(1), icons[1])
eq(provider:GetIconByIndex(2), 132089)
eq(provider:GetIndexOfIcon(132089), 2)
eq(provider:GetIndexOfIcon(132090), nil)
box:SetText("")
eq(provider.GetNumIcons, native)
box:SetText("ambush")
mixin.OnHide(frame)
eq(provider.GetNumIcons, native)
mixin.OnShow(frame)
eq(box:GetText(), "")
eq(provider:GetNumIcons(), #icons)
