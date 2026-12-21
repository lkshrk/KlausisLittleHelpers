local _, ns = ...
local S = ns.IconSearch
local states = setmetatable({}, { __mode = "k" })
local jobs = 0
local function Restore(state)
    local provider = state.provider
    if provider then
        provider.GetNumIcons = state.num
        provider.GetIconByIndex = state.icon
        provider.SetIconTypes = state.types
        provider.GetIndexOfIcon = state.index
        state.provider, state.results = nil, nil
    end
end

local function Bind(frame, state, provider)
    state.binding = true
    frame.IconSelector:SetSelectionsDataProvider(function(i) return provider:GetIconByIndex(i) end,
        function() return provider:GetNumIcons() end)
    state.binding = false
end

local function Show(frame, state, provider)
    Bind(frame, state, provider)
    frame:ReevaluateSelectedIcon()
    if frame:GetSelectedIndex() then frame.IconSelector:ScrollToSelectedIndex()
    elseif frame.IconSelector.ScrollBox then frame.IconSelector.ScrollBox:ScrollToBegin() end
end

local Apply

local function Install(frame, state, provider)
    if state.provider == provider then return end
    state.provider = provider
    state.num, state.icon, state.types, state.index = provider.GetNumIcons, provider.GetIconByIndex, provider.SetIconTypes, provider.GetIndexOfIcon
    provider.GetNumIcons = function() return #state.results end
    provider.GetIconByIndex = function(_, index) return state.results[index] end
    provider.GetIndexOfIcon = function(_, icon)
        local key = S.Key(icon)
        if key == S.QuestionMark() then return 1 end
        for i, result in ipairs(state.results) do
            if S.Key(result) == key then return i end
        end
    end
    provider.SetIconTypes = function(p, types)
        state.types(p, types)
        state.unique = nil
        Apply(frame, state, state.query)
    end
end

local function Native(state, provider)
    local num = state.provider == provider and state.num or provider.GetNumIcons
    local icon = state.provider == provider and state.icon or provider.GetIconByIndex
    return {
        GetNumIcons = function() return num(provider) end,
        GetIconByIndex = function(_, i) return icon(provider, i) end,
    }
end

local function Compute(state, provider, native, query)
    local unique = state.unique
    if not unique or state.uniqueFor ~= provider then
        unique = S.Unique(native)
        state.unique, state.uniqueFor = unique, provider
    end
    local results = { native:GetIconByIndex(1) }
    for _, icon in ipairs(S.Results(native, query, state.names, unique)) do results[#results + 1] = icon end
    return results
end

Apply = function(frame, state, query)
    ns.Async.Cancel(state.job)
    local provider = frame.iconDataProvider
    state.query = query
    if query == "" or not provider or state.provider ~= provider then Restore(state) end
    if not provider then return end
    if query == "" then return Show(frame, state, provider) end
    local native = Native(state, provider)
    state.names = state.names or S.Names()
    ns.Async.Run(state.job, function() return Compute(state, provider, native, query) end, function(good, results)
        if not good or not state.active or state.query ~= query or frame.iconDataProvider ~= provider then return end
        Install(frame, state, provider)
        state.results = results
        Show(frame, state, provider)
    end)
end

local function Tip(button)
    local icon = type(button.GetSelection) == "function" and button:GetSelection() or nil
    local lines = S.TipLines(icon)
    if lines then ns.UI.ShowLinesTooltip(button, lines) end
end

local function Hover(button)
    if type(button) ~= "table" or button.klhIconTip or type(button.HookScript) ~= "function" then return end
    button.klhIconTip = true
    button:HookScript("OnEnter", Tip)
    button:HookScript("OnLeave", function() ns.UI.HideTooltip() end)
end

local function HoverAll(selector)
    if type(selector.EnumerateButtons) ~= "function" then return end
    local ok, iterate, tbl, key = pcall(selector.EnumerateButtons, selector)
    if not ok or type(iterate) ~= "function" then return end
    for button in iterate, tbl, key do Hover(button) end
end

local function Attach(frame)
    if states[frame] then return states[frame] end
    local dropdown = frame.BorderBox and frame.BorderBox.IconTypeDropdown
    if not dropdown or not frame.IconSelector then return end
    jobs = jobs + 1
    local state = { frame = frame, job = "KLH_IconPicker" .. jobs }
    local host = ns.UI.SearchBox(frame.BorderBox, 145, dropdown:GetHeight(), "Search icons")
    host:SetPoint("RIGHT", dropdown, "LEFT", -8, 0)
    local box = host.box
    state.box = box
    box:HookScript("OnTextChanged", function()
        if not state.active then return end
        local query = S.Query(box:GetText())
        state.wanted = query
        if query == state.query then return end
        if query == "" then return Apply(frame, state, query) end
        C_Timer.After(ns.UI.SEARCH_DELAY, function()
            if state.active and state.wanted == query and state.query ~= query then Apply(frame, state, query) end
        end)
    end)
    box:HookScript("OnEscapePressed", function() box:SetText("") end)
    local prompt = frame.BorderBox.DropdownIcon
    local function Visibility()
        local shown = frame.IconSelector:IsShown() and not (prompt and prompt:IsShown())
        host:SetShown(shown)
        if not shown then box:ClearFocus() end
    end
    frame.IconSelector:HookScript("OnShow", Visibility)
    frame.IconSelector:HookScript("OnHide", Visibility)
    if prompt then
        prompt:HookScript("OnShow", Visibility)
        prompt:HookScript("OnHide", Visibility)
    end
    state.visibility = Visibility
    hooksecurefunc(frame.IconSelector, "SetSelectionsDataProvider", function()
        if state.active and not state.binding and (state.query or "") ~= "" then
            state.unique = nil
            Apply(frame, state, state.query)
        end
    end)
    if type(frame.IconSelector.RunSetup) == "function" then
        hooksecurefunc(frame.IconSelector, "RunSetup", function(_, button) Hover(button) end)
    end
    HoverAll(frame.IconSelector)
    state.host = host
    states[frame] = state
    return state
end

function S.Open(frame)
    local state = Attach(frame)
    if not state then return end
    state.active = false
    ns.Async.Cancel(state.job)
    Restore(state)
    state.names, state.unique, state.uniqueFor = nil, nil, nil
    state.box:SetText("")
    state.query, state.wanted = "", ""
    state.visibility()
    state.active = true
end

function S.Close(frame)
    local state = states[frame]
    if not state then return end
    state.active = false
    ns.Async.Cancel(state.job)
    local provider = state.provider
    Restore(state)
    if provider then Bind(frame, state, provider) end
    state.names, state.unique, state.uniqueFor = nil, nil, nil
    state.box:ClearFocus()
    state.box:SetText("")
end

local function Enable()
    local mixin = _G.IconSelectorPopupFrameTemplateMixin
    if not mixin then return end
    hooksecurefunc(mixin, "OnShow", S.Open)
    hooksecurefunc(mixin, "OnHide", S.Close)
end

ns.RegisterFeature({
    key = "IconSearch",
    title = "Icon Search",
    description = "Search Blizzard's icon pickers by name or appearance, and show each icon's IDs on hover.",
    help = "Search by item or spell name, icon filename, or visual tags such as green potion or purple skull. Clear the search to see the full list again. Hover an icon for its name, icon ID and the spell and item IDs that use it. Open Icon Search in the KLH window to browse every icon and copy its IDs.",
    page = "qol", pageOrder = 3,
    alwaysOn = true,
    hub = { section = ns.IconPage.HubSection },
    enable = Enable,
})
