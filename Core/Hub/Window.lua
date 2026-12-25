local _, ns = ...

local WIDTH = 950
local HEIGHT = 496
local TITLE_HEIGHT = 26
local RAIL_WIDTH = 150

function ns.Hub.UI.CreateWindow(hooks)
    hooks = hooks or {}
    local Hub = ns.Hub
    local win = ns.UI.Window({
        name = "KLHHubWindow",
        title = ns.LABEL,
        settingsKey = "Hub",
        width = WIDTH,
        height = HEIGHT,
        titleHeight = TITLE_HEIGHT,
        onSettings = function() Hub.OpenSettings() end,
        onEscape = function() return hooks.onEscape and hooks.onEscape() == true end,
        onShow = function() if hooks.onShow then hooks.onShow() end end,
    })
    local bodyHeight = HEIGHT - TITLE_HEIGHT

    local railHost = CreateFrame("Frame", nil, win.body)
    railHost:SetPoint("TOPLEFT", win.body, "TOPLEFT", 0, 0)
    railHost:SetSize(RAIL_WIDTH, bodyHeight)
    win.rail = Hub.UI.Rail(railHost, {
        onSelect = function(id) Hub.Open(id) end,
        onRunning = function(entry) Hub.Open(entry.section or "helpers", entry.target) end,
        onMore = function() Hub.Open("helpers") end,
    })

    win.pageHost = CreateFrame("Frame", nil, win.body)
    win.pageHost:SetPoint("TOPLEFT", win.body, "TOPLEFT", RAIL_WIDTH, 0)
    win.pageHost:SetSize(WIDTH - RAIL_WIDTH, bodyHeight)
    return win
end
