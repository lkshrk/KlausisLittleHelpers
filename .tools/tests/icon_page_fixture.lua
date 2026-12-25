local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ScrollBar", "ZoneHeader", "HideToggle", "EmptyState", "Window",
    "ProgressBar", "Grid", "TitleBand", "Panel", "TwoLineRow", "FilterButton", "Menu", "SearchBox", "CopyText" }
local FILES = { "Data", "Index", "UI/Grid", "UI/Page", "IconSearch" }
local SPELL, ITEM = 1, 2
local CUSTOM = "INTERFACE\\ICONS\\my_custom_icon"
local EXTRA = 120

local STATES = {
    typical = {},
    searched = { search = "heal" },
    empty = { search = "zzzz" },
    copied = { copy = 1 },
}

local function Facade(accent)
    local function Noop() end
    return {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = Noop,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop,
    }
end

local function Lists()
    local spells, items = { 136225, 135812, 132090 }, { 132090, 134414, CUSTOM }
    for i = 1, EXTRA do spells[#spells + 1] = 140000 + i end
    return { [SPELL] = spells, [ITEM] = items }
end

local function Mixin(fx)
    local mixin = {}
    function mixin:Init(extra, extraOnly, types)
        fx.inits[#fx.inits + 1] = { extra = extra, extraOnly = extraOnly, types = types }
        self.types = types or { SPELL, ITEM }
        self.lists = fx.lists
        fx.providers[#fx.providers + 1] = self
    end
    function mixin:SetIconTypes(types)
        fx.typeCalls[#fx.typeCalls + 1] = types
        self.types = types or { SPELL, ITEM }
    end
    function mixin:GetNumIcons()
        fx.scans = fx.scans + 1
        local n = 1
        for _, t in ipairs(self.types) do n = n + #self.lists[t] end
        return n
    end
    function mixin:GetIconByIndex(i)
        if i == 1 then return 134400 end
        i = i - 1
        for _, t in ipairs(self.types) do
            local list = self.lists[t]
            if i <= #list then return list[i] end
            i = i - #list
        end
    end
    function mixin:Release()
        self.released = (self.released or 0) + 1
        fx.releases = fx.releases + 1
    end
    return mixin
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    env.realWidths = opts.realWidths and true or false
    local saved = {}
    local function SetG(name, value)
        if not saved[name] then saved[name] = { rawget(_G, name) } end
        _G[name] = value
    end
    ns = { Data = {} }
    local register
    if opts.skinned then SetG("EllesmereUI", { RegisterSkin = function(_, fn) register = fn end }) end
    addon("Core/UI.lua"); addon("Core/Skin.lua")
    for _, f in ipairs(CORE) do addon("Core/UI/" .. f .. ".lua") end
    addon("Core/Widgets.lua")
    local settings, charData = {}, opts.charData or {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    ns.Print = function() end
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    SetG("C_Spell", { GetSpellName = function(id) return id == 774 and "Rejuvenation" or nil end })
    SetG("C_Item", { GetItemNameByID = function(id) return id == 6948 and "Hearthstone" or nil end })
    local fx = { env = env, errors = errors, charData = charData, SetG = SetG, lists = Lists(), inits = {}, providers = {},
        typeCalls = {}, releases = 0, scans = 0 }
    SetG("IconDataProviderIconType", { Spell = SPELL, Item = ITEM })
    SetG("IconDataProviderExtraType", { None = 1, Spellbook = 2, Equipment = 3, Transmog = 4 })
    SetG("IconDataProviderMixin", Mixin(fx))
    SetG("CreateAndInitFromMixin", function(mixin, ...)
        local o = {}
        for k, v in pairs(mixin) do o[k] = v end
        o:Init(...)
        return o
    end)
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 })) end
    if opts.probe ~= false then hubFx.Probe() end
    local Pack = setfenv(assert(loadfile(".tools/tests/icon_pack.lua")), getfenv(1))()
    local names = { [136225] = "spell nature heal", [135812] = "spell fire fireball", [132090] = "inv sword 04", [134414] = "inv misc rune 01" }
    for i = 1, EXTRA do names[140000 + i] = "inv extra " .. i end
    ns.IconPacked = opts.packed or {
        names = Pack(names),
        ids = Pack({ [136225] = "774|", [134414] = "|6948", [132090] = "53,96;14|2232" }),
        tags = Pack({ [136225] = "green leaf" }),
    }

    local spec
    local realRegister = ns.RegisterFeature
    ns.RegisterFeature = function(s) spec = s end
    addon("Data/Icons/IconSearchLower.lua")
    for _, name in ipairs(FILES) do addon("Features/IconSearch/" .. name .. ".lua") end
    ns.RegisterFeature = realRegister
    fx.ns, fx.spec, fx.hubFx, fx.skinned, fx.IP = ns, spec, hubFx, opts.skinned == true, ns.IconPage
    local section = spec.hub.section
    local build = section.build
    section.build = function(...)
        fx.page = build(...)
        return fx.page
    end
    ns.Hub.RegisterSection(section, "IconSearch")
    hubFx.Other()

    fx.popups = {}
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function(key, text, _, data)
        fx.popups[#fx.popups + 1] = { key = key, text = text, value = data and data.value }
        return {}
    end
    function fx.Popup() return fx.popups[#fx.popups] end
    function fx.Box() return fx.page.search.box end
    function fx.Type(text)
        local box = fx.Box()
        box:SetText(text)
        env.Fire(box, "OnTextChanged", true)
    end
    function fx.Cells()
        local out = {}
        fx.page.grid.box:ForEachFrame(function(cell) out[#out + 1] = cell end)
        return out
    end
    function fx.Open()
        assert(hubFx.Open("icons"), "icon_page_fixture: the Icons section did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        fx.hub = hubFx.Frame()
        return fx.hub
    end
    function fx.SetState(name)
        local st = assert(STATES[name], "icon_page_fixture: unknown state " .. tostring(name))
        fx.state = name
        fx.Open()
        fx.Type(st.search or "")
        env.RunTimers()
        if st.copy then
            local cell = fx.Cells()[st.copy]
            env.Fire(cell, "OnClick", "LeftButton")
        end
    end
    function fx.Done()
        eq(#errors, 0, "icon_page_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    if opts.open ~= false then fx.SetState(opts.state or "typical") end
    return fx
end
