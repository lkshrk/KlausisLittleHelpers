local _, ns = ...

local name = "KlausisLittleHelpers"
local iconPath = "Interface\\Icons\\INV_Pet_MechanicalSquirrel"
local tooltipLines = { "Klausi's Little Helpers", "Left-click: open", "Right-click: settings", "Drag: move" }
local icon

local function Settings()
    return ns.GetSettings("MinimapButton")
end

local function OnClick(_, button)
    if button == "LeftButton" then
        ns.RunCommand("")
    elseif button == "RightButton" then
        ns.OpenOptions()
    end
end

function KLH_OnAddonCompartmentClick(_, button)
    if not ns.IsRunning("MinimapButton") then return end
    OnClick(nil, button)
end

function KLH_OnAddonCompartmentEnter(_, frame)
    if not ns.IsRunning("MinimapButton") then return end
    local lines = {}
    for i, text in ipairs(tooltipLines) do lines[i] = { left = text, header = i == 1 } end
    ns.UI.ShowLinesTooltip(frame, lines)
end

function KLH_OnAddonCompartmentLeave()
    if not ns.IsRunning("MinimapButton") then return end
    ns.UI.HideTooltip()
end

ns.RegisterFeature({
    key = "MinimapButton",
    title = "Minimap Button",
    description = "Adds a minimap button that opens Klausi's Little Helpers and its settings.",
    help = "Left-click opens Klausi's Little Helpers, right-click these settings. Drag it along the minimap edge to move it.",
    page = "general",
    pageOrder = 3,
    alwaysOn = true,
    defaults = { hide = false },
    enable = function()
        local ldb = _G.LibStub("LibDataBroker-1.1", true)
        local dbIcon = _G.LibStub("LibDBIcon-1.0", true)
        if not ldb or not dbIcon then return end
        icon = dbIcon
        local object = ldb:NewDataObject(name, {
            type = "launcher",
            icon = iconPath,
            OnClick = OnClick,
            OnTooltipShow = function(tt)
                for _, text in ipairs(tooltipLines) do tt:AddLine(text, 1, 1, 1) end
            end,
        })
        icon:Register(name, object, Settings())
    end,
    onReset = function()
        if icon then icon:Refresh(name, Settings()) end
    end,
    options = function()
        return {
            hide = {
                type = "toggle", order = 1, name = "Hide the minimap button",
                desc = "/klh, the key binding and the addon compartment entry still open Klausi's Little Helpers.",
                get = function() return Settings().hide == true end,
                set = function(_, v)
                    Settings().hide = v == true
                    if icon then icon:Refresh(name, Settings()) end
                end,
            },
        }
    end,
})
