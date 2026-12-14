local _, ns = ...
local S = ns.IconSearch
local states = setmetatable({}, { __mode = "k" })

local function QuestionMark()
    return (ns.UI.Textures.Asset("itemUnknown"))
end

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

local function Refilter(state)
    local native = {
        GetNumIcons = function() return state.num(state.provider) end,
        GetIconByIndex = function(_, i) return state.icon(state.provider, i) end,
    }
    local placeholder = native:GetIconByIndex(1)
    local results = { placeholder }
    local key, question = S.Key(placeholder), QuestionMark()
    for _, icon in ipairs(S.Filter(native, state.query, state.names)) do
        local iconKey = S.Key(icon)
        if iconKey ~= key and iconKey ~= question then results[#results + 1] = icon end
    end
    state.results = results
end

local function Bind(frame, state, provider)
    state.binding = true
    frame.IconSelector:SetSelectionsDataProvider(function(i) return provider:GetIconByIndex(i) end,
        function() return provider:GetNumIcons() end)
    state.binding = false
end

local function Apply(frame, state, query)
    Restore(state)
    local provider = frame.iconDataProvider
    state.query = query
    if not provider then return end
    if query ~= "" then
        state.provider = provider
        state.num, state.icon, state.types, state.index = provider.GetNumIcons, provider.GetIconByIndex, provider.SetIconTypes, provider.GetIndexOfIcon
        state.names = state.names or S.Names()
        Refilter(state)
        provider.GetNumIcons = function() return #state.results end
        provider.GetIconByIndex = function(_, index) return state.results[index] end
        provider.GetIndexOfIcon = function(_, icon)
            local key = S.Key(icon)
            if key == QuestionMark() then return 1 end
            for i, result in ipairs(state.results) do
                if S.Key(result) == key then return i end
            end
        end
        provider.SetIconTypes = function(p, types)
            state.types(p, types)
            Refilter(state)
        end
    end
    Bind(frame, state, provider)
    frame:ReevaluateSelectedIcon()
    if frame:GetSelectedIndex() then frame.IconSelector:ScrollToSelectedIndex()
    elseif frame.IconSelector.ScrollBox then frame.IconSelector.ScrollBox:ScrollToBegin() end
end

local function Attach(frame)
    if states[frame] then return states[frame] end
    local dropdown = frame.BorderBox and frame.BorderBox.IconTypeDropdown
    if not dropdown or not frame.IconSelector then return end
    local state = {}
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
            Apply(frame, state, state.query)
        end
    end)
    state.host = host
    states[frame] = state
    return state
end

function S.Open(frame)
    local state = Attach(frame)
    if not state then return end
    state.active = false
    Restore(state)
    state.names = nil
    state.box:SetText("")
    state.query, state.wanted = "", ""
    state.visibility()
    state.active = true
end

function S.Close(frame)
    local state = states[frame]
    if not state then return end
    state.active = false
    local provider = state.provider
    Restore(state)
    if provider then Bind(frame, state, provider) end
    state.names = nil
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
    description = "Search Blizzard's icon pickers by name or appearance.",
    help = "Search by item or spell name, icon filename, or visual tags such as green potion or purple skull. Clear the search to see the full list again.",
    page = "qol", pageOrder = 3,
    alwaysOn = true,
    enable = Enable,
})
