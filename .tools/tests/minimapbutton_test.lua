local names = { "LibStub", "AddonCompartmentFrame", "KLH_OnAddonCompartmentClick", "KLH_OnAddonCompartmentEnter", "KLH_OnAddonCompartmentLeave" }
local saved = {}
for _, name in ipairs(names) do saved[name] = rawget(_G, name) end
local oldNS = ns
local good, problem = pcall(function()
    local spec, object, db, menuItems, shownTooltip, hiddenTooltip
    local calls, settings, opened, hubToggles = {}, { hide = false }, 0, 0
    local running = false
    local ldb = { NewDataObject = function(_, name, obj) eq(name, "KlausisLittleHelpers"); object = obj; return obj end }
    local icon = {}
    for _, method in ipairs({ "Register", "Show", "Hide", "Refresh" }) do
        icon[method] = function(_, name, obj, data) calls[method] = { name, obj, data }; if method == "Register" then db = data end end
    end
    _G.LibStub = function(name, silent)
        ok(silent)
        if name == "LibDataBroker-1.1" then return ldb end
        if name == "LibDBIcon-1.0" then return icon end
    end
    ns = {
        RegisterFeature = function(s) spec = s end,
        IsRunning = function() return running end,
        GetSettings = function(key) eq(key, "MinimapButton"); return settings end,
        OpenOptions = function() opened = opened + 1 end,
        RunCommand = function(text) eq(text, ""); hubToggles = hubToggles + 1 end,
        UI = {
            ContextMenu = function(_, items) menuItems = items end,
            ShowLinesTooltip = function(owner, lines) shownTooltip = { owner, lines } end,
            HideTooltip = function() hiddenTooltip = true end,
        },
    }
    addon("Features/MinimapButton/MinimapButton.lua")
    eq(spec.page, "general"); eq(spec.pageOrder, 3); ok(spec.alwaysOn); eq(spec.defaults.hide, false, "shown by default")
    _G.KLH_OnAddonCompartmentEnter(nil, {})
    _G.KLH_OnAddonCompartmentClick(nil, "LeftButton")
    _G.KLH_OnAddonCompartmentClick(nil, "RightButton")
    _G.KLH_OnAddonCompartmentLeave()
    eq(shownTooltip, nil); eq(hiddenTooltip, nil); eq(opened, 0); eq(hubToggles, 0)
    eq(menuItems, nil, "compartment inactive when the feature did not start")
    running = true
    spec.enable()
    eq(calls.Register[1], "KlausisLittleHelpers")
    eq(object.type, "launcher"); eq(object.icon, "Interface\\Icons\\INV_Pet_MechanicalSquirrel"); eq(db, settings); eq(settings.hide, false)
    local frame = {}
    object.OnClick(frame, "LeftButton"); eq(hubToggles, 1); eq(opened, 0)
    object.OnClick(frame, "RightButton"); eq(opened, 1); eq(hubToggles, 1); eq(menuItems, nil, "no menu")
    local lines = {}
    object.OnTooltipShow({ AddLine = function(_, text) lines[#lines + 1] = text end })
    eq(table.concat(lines, "|"), "Klausi's Little Helpers|Left-click: open|Right-click: settings|Drag: move")
    local hide = spec.options().hide
    eq(hide.type, "toggle"); eq(hide.name, "Hide the minimap button"); eq(hide.get(), false)
    hide.set(nil, true); eq(settings.hide, true, "the toggle writes LibDBIcon's hide flag"); eq(hide.get(), true)
    eq(calls.Refresh[2], settings, "and LibDBIcon applies it at once")
    hide.set(nil, false); eq(settings.hide, false); eq(calls.Refresh[2].hide, false)
    settings = { hide = true, minimapPos = 90 }; spec.onReset()
    eq(calls.Refresh[2], settings, "a profile switch applies the profile's flag"); eq(settings.hide, true); eq(settings.minimapPos, 90); eq(hide.get(), true)
    settings = { minimapPos = 90 }; spec.onReset(); eq(calls.Refresh[2], settings); eq(hide.get(), false, "a reset shows it again")
    _G.KLH_OnAddonCompartmentEnter(nil, frame); eq(shownTooltip[1], frame); eq(#shownTooltip[2], 4)
    _G.KLH_OnAddonCompartmentClick("KlausisLittleHelpers", "LeftButton"); eq(hubToggles, 2)
    _G.KLH_OnAddonCompartmentClick("KlausisLittleHelpers", "RightButton"); eq(opened, 2)
    _G.KLH_OnAddonCompartmentLeave(); ok(hiddenTooltip)
    object = nil; icon = nil; spec.enable(); eq(object, nil)
end)
ns = oldNS
for _, name in ipairs(names) do _G[name] = saved[name] end
if not good then error(problem, 0) end
