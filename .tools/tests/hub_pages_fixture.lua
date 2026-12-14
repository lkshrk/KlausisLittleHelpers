local CORE = { "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ProgressBar", "ZoneHeader", "EmptyState", "Window",
    "Grid", "TitleBand", "ColumnHeader", "Panel", "TwoLineRow", "StatCell" }

local function Facade(accent, looks)
    local function Noop() end
    return {
        GetAccentColor = function() return accent[1], accent[2], accent[3] end,
        GetPanelColor = function() return 0.1, 0.11, 0.12, 0.9 end,
        OnLooksChanged = function(fn) looks[#looks + 1] = fn end,
        Shell = Noop, Button = Noop, EditBox = Noop, Panel = Noop, Inset = Noop, PageButton = Noop, CloseButton = Noop,
        ApplyBarFill = Noop,
    }
end

local function PlainSection(id, group, order, title)
    return {
        id = id, group = group, order = order, title = title,
        build = function(host, width, height)
            local page = CreateFrame("Frame", nil, host)
            page:SetAllPoints(host)
            page:SetSize(width, height)
            return page
        end,
        show = function() end,
    }
end

-- Runs in the calling test's environment (setfenv): addon, ns and the asserts are that file's.
return function(opts)
    opts = opts or {}
    local F = assert(loadfile(".tools/tests/frames.lua"))()
    local env = F.Install()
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
    local settings, charData = {}, {}
    ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    ns.LABEL = "Klausi's Little Helpers"
    local errors = {}
    SetG("geterrorhandler", function() return function(e) errors[#errors + 1] = tostring(e) end end)
    SetG("UISpecialFrames", {})
    local hubFx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install()
    if opts.atlases == "all" then
        for _, spec in pairs(ns.UI.Textures.NAMES) do
            if spec.atlas then env.atlases[spec.atlas] = { file = "atlasfile", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
        end
    end
    local looks = {}
    if opts.skinned then register(Facade({ 0.2, 0.4, 0.8 }, looks)) end
    if opts.probe ~= false then hubFx.Probe() end

    local long = string.rep("A long line of text that never fits. ", 8)
    local function Text(s) return opts.cut and (s .. " " .. long) or s end
    local fx = { rep = { lines = {} }, farm = { entry = { text = Text("Farming Felwood") } } }
    if not opts.empty then
        fx.rep.lines = {
            { text = Text("Argent Dawn: 3 quests ready"), section = "reputation", target = { faction = 529 } },
            { text = Text("Soulstone is ready"), color = "green" },
        }
        ns.Hub.AddFeature({ key = "Farm", title = "Farm Tracker", hub = { helper = false, running = function() return fx.farm.entry end } })
        ns.Hub.AddFeature({ key = "Rep", title = "Rep Finder", description = "Find reputation quests.", hub = {
            section = PlainSection("reputation", "track", 10, "Reputation"),
            today = function() return fx.rep.lines end,
            helper = { state = function() return "Idle", "grey" end, running = function() return false end, toggle = function() end },
        } })
        ns.Hub.AddFeature({ key = "Gated", title = "Gated", description = "Needs an addon.", requires = { "Auctionator" }, hub = { helper = { open = function() end } } })
        ns.Hub.AddFeature({ key = "Off", title = "Switchable", description = "Can be switched off.", hub = { helper = { open = function() end }, today = function() return { { text = "Never shown" } } end } })
        hubFx.SetRunning("Off", false)
        for _, key in ipairs({ "FarmTracker", "RepTracker" }) do
            ns.Hub.AddFeature({ key = key, title = key, hub = { helper = {
                state = function() return "Idle", "grey" end,
                running = function() return false end, toggle = function() end, open = function() end,
            } } })
        end
        ns.Hub.AddFeature({ key = "Configurable", title = "Configurable", description = "Has options.", options = function() return {} end, hub = { helper = { open = function() end } } })
    end
    hubFx.Other()

    fx.ns, fx.env, fx.errors, fx.hubFx, fx.skinned = ns, env, errors, hubFx, opts.skinned == true
    function fx.Open()
        assert(hubFx.Open("today"), "hub_pages_fixture: the Today section did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        fx.hub = hubFx.Frame()
        return fx.hub
    end
    function fx.Done()
        eq(#errors, 0, "hub_pages_fixture: errors under the hub's error handler: " .. tostring(errors[1]))
        for name, v in pairs(saved) do _G[name] = v[1] end
        saved = {}
        env.Restore()
    end
    local build = ns.HubToday.SECTION.build
    ns.HubToday.SECTION.build = function(...)
        fx.today = build(...)
        return fx.today
    end
    local helpersBuild = ns.HubHelpers.SECTION.build
    ns.HubHelpers.SECTION.build = function(...)
        fx.helpers = helpersBuild(...)
        return fx.helpers
    end
    function fx.OpenHelpers()
        assert(hubFx.Open("helpers"), "hub_pages_fixture: the Helpers section did not open: " .. table.concat(errors, "; "))
        env.RunTimers()
        fx.hub = hubFx.Frame()
        return fx.hub
    end
    fx.Open()
    return fx
end
