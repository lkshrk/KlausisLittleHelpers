local function noop() end
local question = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
local S = {
    Names = function() return {} end,
    Query = function(text) return text end,
    Key = function(icon) return icon == question and 134400 or icon end,
    Filter = function(provider, query)
        local results = {}
        for i = 1, provider:GetNumIcons() do
            local icon = provider:GetIconByIndex(i)
            if query == "all" or query == tostring(icon) then results[#results + 1] = icon end
        end
        return results
    end,
}
ns.IconSearch = S
local spec
ns.RegisterFeature = function(value) spec = value end
_G.IconSelectorPopupFrameTemplateMixin = { OnShow = noop, OnHide = noop }
_G.hooksecurefunc = function(object, method, hook)
    local original = object[method]
    object[method] = function(...)
        original(...)
        hook(...)
    end
end
local function Widget()
    local w = { shown = true, scripts = {}, text = "" }
    function w:HookScript(event, fn) self.scripts[event] = fn end
    function w:SetShown(on)
        if self.shown == on then return end
        self.shown = on
        local fn = self.scripts[on and "OnShow" or "OnHide"]
        if fn then fn(self) end
    end
    function w:IsShown() return self.shown end
    function w:Show() self:SetShown(true) end
    function w:Hide() self:SetShown(false) end
    function w:SetText(text)
        self.text = text
        if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
    end
    function w:GetText() return self.text end
    w.SetPoint, w.ClearFocus = noop, noop
    return w
end
local host
ns.UI = { Textures = { Asset = function() return 134400 end }, SearchBox = function()
    host = Widget()
    host.box = Widget()
    return host
end }
local timers = {}
_G.C_Timer = { After = function(_, fn) fn() end }
assert(loadfile("Features/IconSearch/IconSearch.lua"))(nil, ns)
spec.enable()

local function Provider(values)
    local p = { icons = values }
    function p:GetNumIcons() return #self.icons end
    function p:GetIconByIndex(i) return self.icons[i] end
    function p:GetIndexOfIcon(icon)
        if icon == 134400 then return 1 end
        for i, value in ipairs(self.icons) do if value == icon then return i end end
    end
    function p:SetIconTypes(icons) self.icons = icons end
    return p
end

local function Picker(captured, prompt)
    local selector = Widget()
    local frame = { IconSelector = selector, BorderBox = { IconTypeDropdown = { GetHeight = function() return 24 end }, DropdownIcon = prompt } }
    function selector:SetSelectionsDataProvider(getIcon, getCount)
        self.getSelectionByIndex, self.getNumSelections = getIcon, getCount
        self:UpdateSelections()
    end
    function selector:UpdateSelections()
        self.visible = {}
        for i = 1, self.getNumSelections() do self.visible[i] = self.getSelectionByIndex(i) end
    end
    function selector:ScrollToSelectedIndex() end
    function frame:GetSelectedIndex() return self.index end
    function frame:ReevaluateSelectedIcon() self.index = self.iconDataProvider:GetIndexOfIcon(self.selectedIcon) end
    function frame:Bind()
        if captured then
            local p = self.iconDataProvider
            local icon, num = p.GetIconByIndex, p.GetNumIcons
            selector:SetSelectionsDataProvider(function(i) return icon(p, i) end, function() return num(p) end)
        else
            selector:SetSelectionsDataProvider(function(i) return self.iconDataProvider:GetIconByIndex(i) end,
                function() return self.iconDataProvider:GetNumIcons() end)
        end
    end
    frame.iconDataProvider = Provider({ question, 17, 18 })
    frame.selectedIcon = 18
    frame:Bind()
    return frame, selector
end

for _, captured in ipairs({ false, true }) do
    local prompt = Widget()
    prompt:Hide()
    local frame, selector = Picker(captured, prompt)
    local p = frame.iconDataProvider
    local nativeNum = p.GetNumIcons
    S.Open(frame)
    eq(host:IsShown(), true)
    prompt:Show()
    eq(host:IsShown(), false)
    prompt:Hide()
    eq(host:IsShown(), true)
    selector:Hide()
    eq(host:IsShown(), false)
    selector:Show()
    eq(host:IsShown(), true)
    host.box:SetText("18")
    eq(#selector.visible, 2)
    eq(selector.visible[1], question)
    eq(selector.visible[2], 18)
    eq(frame.index, 2)
    eq(p:GetIndexOfIcon(134400), 1)
    eq(p:GetIndexOfIcon(question), 1)
    frame:Bind()
    host.box:SetText("")
    eq(p.GetNumIcons, nativeNum)
    eq(#selector.visible, 3)
    eq(selector.visible[2], 17)
    host.box:SetText("all")
    eq(#selector.visible, 3)
    p:SetIconTypes({ question, 19 })
    selector:UpdateSelections()
    eq(#selector.visible, 2)
    eq(selector.visible[2], 19)
    host.box:SetText("absent")
    eq(#selector.visible, 1)
    eq(selector.visible[1], question)
    local p2 = Provider({ question, 20, 21 })
    frame.iconDataProvider = p2
    frame:Bind()
    eq(p.GetNumIcons, nativeNum)
    eq(#selector.visible, 1)
    host.box:SetText("21")
    eq(selector.visible[2], 21)
    S.Close(frame)
    selector:UpdateSelections()
    eq(#selector.visible, 3)
    eq(selector.visible[2], 20)
    S.Open(frame)
    eq(host.box:GetText(), "")
    eq(#selector.visible, 3)
    S.Close(frame)
end

do
    _G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
    local frame, selector = Picker(false)
    S.Open(frame)
    host.box:SetText("1")
    host.box:SetText("18")
    eq(#timers, 2, "each change waits")
    eq(#selector.visible, 3, "nothing filters before the delay")
    timers[1]()
    eq(#selector.visible, 3, "a superseded query does not filter")
    timers[2]()
    eq(#selector.visible, 2); eq(selector.visible[2], 18)
    local binds = 0
    hooksecurefunc(selector, "SetSelectionsDataProvider", function() binds = binds + 1 end)
    host.box:SetText("18")
    eq(#timers, 2, "the same query does not filter again")
    host.box:SetText("17")
    host.box:SetText("")
    eq(#selector.visible, 3, "clearing applies at once")
    timers[3]()
    eq(#selector.visible, 3, "a query cleared before its delay is dropped")
    eq(binds, 1)
    S.Close(frame)
    local bare = { IconSelector = Widget(), BorderBox = {} }
    S.Open(bare); S.Open(bare); S.Close(bare)
    ok(true, "a picker without the icon type dropdown is left alone")
end
