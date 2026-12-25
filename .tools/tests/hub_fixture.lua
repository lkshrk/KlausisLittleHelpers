-- Runs in the calling test's environment (setfenv): addon and ns are that file's; ns.UI with UI.Window must be loaded first.
local fx = {}

local NEEDS = {
    { "Layout", "Core/UI.lua" }, { "OnLooksChanged", "Core/UI.lua" }, { "PanelFill", "Core/Skin.lua" },
    { "Palette", "Core/UI/Palette.lua" }, { "Textures", "Core/UI/Textures.lua" }, { "Style", "Core/UI/Style.lua" },
    { "IconButton", "Core/UI/IconButton.lua" }, { "Window", "Core/UI/Window.lua" },
    { "ScrollArea", "Core/UI/ScrollArea.lua" }, { "ZoneHeader", "Core/UI/ZoneHeader.lua" }, { "EmptyState", "Core/UI/EmptyState.lua" },
}

function fx.Install(opts)
    opts = opts or {}
    local UI = ns.UI or {}
    for _, need in ipairs(NEEDS) do
        assert(UI[need[1]], "hub_fixture: load " .. need[2] .. " before Install() (ns.UI." .. need[1] .. " is missing)")
    end
    local calls = { options = {}, featureOptions = {} }
    local running, failed = {}, {}
    ns.EnableFailed = function(key) return failed[key] == true end
    ns.IsRunning = function(key) return running[key] ~= false end
    ns.OpenOptions = function(...) calls.options[#calls.options + 1] = { ... } end
    ns.OpenFeatureOptions = function(key) calls.featureOptions[#calls.featureOptions + 1] = key end
    if not ns.CharData then
        local charData = {}
        ns.CharData = function(key) charData[key] = charData[key] or {}; return charData[key] end
    end
    if not ns.GetSettings then
        local settings = {}
        ns.GetSettings = function(key) settings[key] = settings[key] or {}; return settings[key] end
    end
    if not ns.Print then
        calls.printed = {}
        ns.Print = function(msg) calls.printed[#calls.printed + 1] = msg end
    end
    local loaded = {}
    if not ns.AddonLoaded then ns.AddonLoaded = function(name) return loaded[name] == true end end
    if not ns.MissingAddons then
        ns.MissingAddons = function(spec, isLoaded)
            local missing = {}
            for _, name in ipairs(spec.requires or {}) do
                if not isLoaded(name) then missing[#missing + 1] = name end
            end
            return missing
        end
    end
    if not ns.RequiresText then
        ns.RequiresText = function(missing, title)
            local names = {}
            for i, name in ipairs(missing) do names[i] = title and title(name) or name end
            return "Requires: " .. table.concat(names, ", ")
        end
    end
    if not ns.Relevant then ns.Relevant = function(spec) return spec.available == nil or spec.available() == true end end
    if not ns.SwitchesLive then ns.SwitchesLive = function(spec) return spec.disable ~= nil or spec.live == true end end
    if not ns.AddonTitle then ns.AddonTitle = function() return nil end end
    local SKIP = { Today = opts.noToday, TodayReady = opts.noToday, TodayRunning = opts.noToday, Helpers = opts.noHelpers }
    for _, f in ipairs({ "Grid", "ProgressBar", "TitleBand", "ColumnHeader", "Panel", "TwoLineRow", "StatCell" }) do
        if not UI[f] then addon("Core/UI/" .. f .. ".lua") end
    end
    for _, f in ipairs({ "Contract", "Hub", "Rail", "Window", "Today", "TodayReady", "TodayRunning", "Helpers" }) do
        if not SKIP[f] then addon("Core/Hub/" .. f .. ".lua") end
    end

    local Hub = ns.Hub
    local other, probe
    local out = { Register = Hub.RegisterSection, Open = Hub.Open, Frame = Hub.Frame, calls = calls }
    function out.SetRunning(key, on) running[key] = on and true or false end
    function out.SetFailed(key, on) failed[key] = on and true or false end
    function out.SetLoaded(name, on) loaded[name] = on and true or false end
    function out.Other()
        if not other then
            other = true
            Hub.RegisterSection({
                id = "other", group = "tools", order = 50, title = "Other",
                build = function(host, width, height)
                    local page = CreateFrame("Frame", nil, host)
                    page:SetAllPoints(host)
                    page:SetSize(width, height)
                    return page
                end,
                show = function() end,
            })
        end
        return "other"
    end
    function out.Probe()
        if not probe then
            probe = true
            Hub.AddFeature({ key = "Probe", title = "Probe", hub = {
                helper = false,
                running = function() return { text = "Probe running entry whose text is cut at the rail width" } end,
            } })
        end
    end
    return out
end

return fx
