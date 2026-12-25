local NAMES = { "C_AddOns", "InCombatLockdown", "geterrorhandler", "Settings", "GetRealmName", "UnitName", "UnitClass",
    "UnitRace", "UnitFactionGroup", "GetCurrentRegion", "GetLocale", "FONT_COLOR_CODE_CLOSE", "NORMAL_FONT_COLOR_CODE",
    "RED_FONT_COLOR_CODE", "HIGHLIGHT_FONT_COLOR_CODE", "LibStub", "KLH_Store_Pages", "EllesmereUI" }

-- Mirrors WSkin.Dropdown in EllesmereUIBlizzardSkin/Core/EUI_BlizzardSkin_WindowEngine.lua; skin parts carry .skin.
local function Dropdown(dd)
    for _, r in ipairs({ dd:GetRegions() }) do
        if r:GetObjectType() == "Texture" then r:SetAlpha(0) end
    end
    local function Solid(layer, a)
        local t = dd:CreateTexture(nil, layer)
        t:SetColorTexture(1, 1, 1, a)
        t:SetAllPoints(dd)
        t.skin = true
        return t
    end
    Solid("BACKGROUND", 0.97)
    Solid("HIGHLIGHT", 0.05)
    local arrow = dd:CreateTexture(nil, "OVERLAY")
    arrow:SetAtlas("Azerite-PointingArrow")
    arrow:SetSize(14, 10)
    arrow:SetPoint("RIGHT", dd, "RIGHT", -6, 0)
    arrow.skin = true
end

local function Facade(looks)
    local function Noop() end
    return {
        GetAccentColor = function() return 0.2, 0.4, 0.8 end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = function(fn) looks[#looks + 1] = fn end,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop, Dropdown = Dropdown, Checkbox = Noop,
    }
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local saved = {}
    for _, k in ipairs(NAMES) do saved[k] = { rawget(_G, k) } end
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
    local fx = { env = env, missing = {} }

    function fx.Restore()
        env.Restore()
        for _, k in ipairs(NAMES) do _G[k] = saved[k][1] end
    end

    local good, problem = pcall(function()
        env.realWidths = true
        _G.C_AddOns = { IsAddOnLoaded = function() return true end }
        _G.InCombatLockdown = function() return false end
        _G.geterrorhandler = function() return function(e) error(e, 0) end end
        _G.Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = function() end }
        _G.GetRealmName = function() return "Realm" end
        _G.UnitName = function() return "Char" end
        _G.UnitClass = function() return "Mage", "MAGE" end
        _G.UnitRace = function() return "Human", "Human" end
        _G.UnitFactionGroup = function() return "Alliance" end
        _G.GetCurrentRegion = function() return 1 end
        _G.GetLocale = function() return "enUS" end
        _G.FONT_COLOR_CODE_CLOSE, _G.NORMAL_FONT_COLOR_CODE = "|r", "|cffffd200"
        _G.RED_FONT_COLOR_CODE, _G.HIGHLIGHT_FONT_COLOR_CODE = "|cffff2020", "|cffffffff"
        _G.LibStub = nil
        local register
        _G.EllesmereUI = opts.skinned and { RegisterSkin = function(_, fn) register = fn end } or nil
        for _, p in ipairs({ "Libs/LibStub/LibStub.lua", "Libs/CallbackHandler-1.0/CallbackHandler-1.0.lua",
            "Libs/AceDB-3.0/AceDB-3.0.lua", "Libs/AceDBOptions-3.0/AceDBOptions-3.0.lua" }) do
            assert(loadfile(p))("KlausisLittleHelpers", {})
        end
        local db = _G.LibStub("AceDB-3.0"):New("KLH_Store_Pages", { profile = {} }, true)
        local profiles = _G.LibStub("AceDBOptions-3.0"):GetOptionsTable(db)
        fx.db = db

        addon("Core/Core.lua"); addon("Core/UI.lua"); addon("Core/Skin.lua")
        if register then register(Facade({})) end
        for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "Menu", "ScrollArea", "Confirm" }) do
            addon("Core/UI/" .. f .. ".lua")
        end
        for _, f in ipairs({ "Widgets", "Widgets/Checkbox", "Widgets/Dropdown", "Widgets/Slider", "Widgets/Action", "Widgets/Input", "Widgets/List" }) do
            addon("Core/" .. f .. ".lua")
        end
        addon("Core/Reputation.lua"); addon("Core/Waypoints.lua")
        for _, g in ipairs({ "TomTom", "ShortestPath", "Game", "EllesmereUI" }) do addon("Core/Guidance/" .. g .. ".lua") end
        addon("Core/OptionsModel.lua"); addon("Core/Options.lua"); addon("Core/OptionsSidebar.lua"); addon("Core/OptionsWindow.lua")

        local everySpec, everyKey, settings = {}, {}, {}
        local function Copy(t)
            local out = {}
            for k, v in pairs(t or {}) do out[k] = type(v) == "table" and Copy(v) or v end
            return out
        end
        local stub = setmetatable({
            RegisterFeature = function(spec) everySpec[spec.key] = spec; everyKey[#everyKey + 1] = spec.key end,
            GetSettings = function(key)
                if not settings[key] then settings[key] = Copy(everySpec[key] and everySpec[key].defaults) end
                return settings[key]
            end,
            Data = {}, RoutePlanner = {}, WritState = {}, WritSearch = {}, WritPage = { HubSection = { id = "writs" } },
        }, { __index = ns })
        local toc = assert(assert(loadfile(".tools/tests/toc.lua"))().Open())
        for line in toc:lines() do
            local path = line:match("^(Features\\%S+%.lua)")
            if path then
                local loaded, why = pcall(addonInto, (path:gsub("\\", "/")), stub)
                ok(loaded, path .. " loads: " .. tostring(why))
            end
        end
        toc:close()
        ns.GetSettings = stub.GetSettings
        fx.Settings = stub.GetSettings
        function fx.AddFeature(spec)
            ns.FEATURE_CLIENTS[spec.key] = "all"
            everySpec[spec.key] = spec
            everyKey[#everyKey + 1] = spec.key
        end
        local forever = true
        local ctx = { isLoaded = function(name) return not fx.missing[name] end, settings = stub.GetSettings, profiles = profiles,
            title = function(name) return name end }
        ns.OptionsRoot = function()
            ctx.isForever = forever
            return ns.BuildOptionsTable(everySpec, everyKey, ctx)
        end

        local host = CreateFrame("Frame", nil, UIParent)
        host:SetSize(800, 470)
        fx.Win = ns.OptionsWindow
        fx.Win.Build(host, 800, 470)
        fx.ns = ns
        function fx.SetClient(client)
            forever = client == "forever"
            ns.IS_FOREVER = forever
        end
        function fx.Entries() return ns.OptionsModel.Entries(ns.OptionsRoot()) end
    end)
    if not good then
        fx.Restore()
        error(problem, 0)
    end
    return fx
end
