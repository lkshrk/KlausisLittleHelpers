local function noop() end
local question = "INTERFACE\\ICONS\\INV_MISC_QUESTIONMARK"
local S = {
    Names = function() return {} end,
    TipLines = function(icon) return { { left = tostring(icon) } } end,
    Query = function(text) return text end,
    Key = function(icon) return icon == question and 134400 or icon end,
    Filter = function(_, query, _, unique)
        local results = {}
        for _, icon in ipairs(unique.icons) do
            ns.Async.Yield()
            if query == "all" or query == tostring(icon) then results[#results + 1] = icon end
        end
        return results
    end,
}
local uniques = 0
S.Unique = function(provider)
    uniques = uniques + 1
    local icons = {}
    for i = 1, provider:GetNumIcons() do
        ns.Async.Yield()
        icons[#icons + 1] = provider:GetIconByIndex(i)
    end
    return { icons = icons }
end
S.QuestionMark = function() return 134400 end
S.Results = function(provider, query, names, unique)
    local first, results = S.Key(provider:GetIconByIndex(1)), {}
    for _, icon in ipairs(S.Filter(provider, query, names, unique or S.Unique(provider))) do
        local key = S.Key(icon)
        if key ~= first and key ~= S.QuestionMark() then results[#results + 1] = icon end
    end
    return results
end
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
local tips = {}
ns.UI.ShowLinesTooltip = function(owner, lines) tips[#tips + 1] = { owner = owner, lines = lines } end
ns.UI.HideTooltip = function() tips[#tips + 1] = "hide" end
ns.IconPage = { HubSection = {} }
addon("Core/Async.lua")
addon("Features/IconSearch/Data.lua")
addon("Features/IconSearch/PickerHooks.lua")
addon("Features/IconSearch/EUIPicker.lua")
addon("Features/IconSearch/IconSearch.lua")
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

do
    local function Button(icon)
        local b = Widget()
        function b:GetSelection() return icon end
        return b
    end
    local frame, selector = Picker(false, nil)
    local early = Button(17)
    function selector:EnumerateButtons()
        local list, i = { early }, 0
        return function() i = i + 1 return list[i] end, nil, nil
    end
    function selector:RunSetup() end
    S.Open(frame)
    tips = {}
    early.scripts.OnEnter(early)
    eq(tips[1].owner, early, "a button drawn before the hook shows a tooltip"); eq(tips[1].lines[1].left, "17", "naming its own icon")
    early.scripts.OnLeave(early); eq(tips[2], "hide")
    local later = Button(18)
    selector:RunSetup(later, 2)
    later.scripts.OnEnter(later)
    eq(tips[3].lines[1].left, "18", "a button set up later gets one too")
    local enter = later.scripts.OnEnter
    selector:RunSetup(later, 3)
    eq(later.scripts.OnEnter, enter, "a reused button is hooked once")
    S.Close(frame)
end

do
    local slices, searches, now = {}, {}, 0
    _G.C_Timer = { After = function(delay, fn)
        local queue = delay == 0 and slices or searches
        queue[#queue + 1] = fn
    end }
    _G.debugprofilestop = function() now = now + 1; return now end
    local function Drain()
        local n = 0
        while slices[1] do table.remove(slices, 1)(); n = n + 1 end
        return n
    end
    local frame, selector = Picker(false)
    local many = { question }
    for i = 1, 300 do many[#many + 1] = 1000 + i end
    frame.iconDataProvider = Provider(many)
    frame.selectedIcon = nil
    frame:Bind()
    local p = frame.iconDataProvider
    local nativeNum = p.GetNumIcons
    S.Open(frame)
    uniques = 0
    host.box:SetText("1005")
    table.remove(searches, 1)()
    eq(#selector.visible, 301, "a search runs as a job: the grid keeps its list meanwhile")
    eq(p.GetNumIcons, nativeNum, "and the provider its own methods")
    ok(Drain() > 1, "the filter runs over several frames")
    eq(#selector.visible, 2, "then the grid shows the matches"); eq(selector.visible[2], 1005)
    host.box:SetText("1007")
    table.remove(searches, 1)()
    eq(selector.visible[2], 1005, "a new search keeps the old matches until it ends")
    host.box:SetText("1009")
    table.remove(searches, 1)()
    local binds = 0
    hooksecurefunc(selector, "SetSelectionsDataProvider", function() binds = binds + 1 end)
    Drain()
    eq(binds, 1, "a newer query replaces the older one: one result drawn")
    eq(selector.visible[2], 1009)
    eq(uniques, 1, "the provider is walked once per open, not per query")
    p:SetIconTypes(many)
    Drain()
    eq(uniques, 2, "a new icon type walks it again")
    eq(selector.visible[2], 1009)
    host.box:SetText("1011")
    table.remove(searches, 1)()
    binds = 0
    S.Close(frame)
    eq(binds, 1, "closing rebinds the native list once")
    Drain()
    eq(binds, 1, "and cancels the running search")
    eq(p.GetNumIcons, nativeNum)
    selector:UpdateSelections()
    eq(#selector.visible, 301)

    local combat, waits = true, {}
    _G.InCombatLockdown = function() return combat end
    ns.UI.Defer = function(key, fn) waits[#waits + 1] = { key, fn } end
    local function EndCombat()
        combat = false
        for _, w in ipairs(waits) do w[2]() end
        waits = {}
        Drain()
    end
    S.Open(frame)
    host.box:SetText("1005")
    table.remove(searches, 1)()
    Drain()
    eq(#selector.visible, 301, "a search in combat keeps the full list shown")
    eq(#waits, 1, "and waits for the end of combat")
    EndCombat()
    eq(#selector.visible, 2, "then shows the matches"); eq(selector.visible[2], 1005)
    combat = true
    host.box:SetText("1007")
    table.remove(searches, 1)()
    Drain()
    eq(selector.visible[2], 1005, "a later search in combat keeps the last matches shown")
    EndCombat()
    eq(selector.visible[2], 1007, "and applies after it")
    combat = true
    host.box:SetText("1009")
    table.remove(searches, 1)()
    host.box:SetText("")
    eq(#selector.visible, 301, "clearing the search in combat restores the full list at once")
    EndCombat()
    eq(#selector.visible, 301, "and the cancelled search draws nothing after combat")
    S.Close(frame)
    _G.InCombatLockdown, ns.UI.Defer = nil, nil
    _G.debugprofilestop = nil
end
