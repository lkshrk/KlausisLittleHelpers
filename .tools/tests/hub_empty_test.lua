local F = assert(loadfile(".tools/tests/frames.lua"))()
local env = F.Install()
_G.geterrorhandler = function() return function() end end
_G.UISpecialFrames = {}
ns.LABEL = "Klausi's Little Helpers"
addon("Core/UI.lua"); addon("Core/Skin.lua")
for _, f in ipairs({ "Palette", "Textures", "Style", "Button", "IconButton", "ScrollArea", "ZoneHeader", "EmptyState", "Window" }) do addon("Core/UI/" .. f .. ".lua") end
local fx = setfenv(assert(loadfile(".tools/tests/hub_fixture.lua")), getfenv(1))().Install({ noToday = true, noHelpers = true })

local refreshed = 0
fx.Register({
    id = "solo", group = "tools", order = 10, title = "Solo",
    build = function(host, w, h)
        local page = CreateFrame("Frame", nil, host)
        page:SetAllPoints(host); page:SetSize(w, h)
        return page
    end,
    show = function() end,
    refresh = function() refreshed = refreshed + 1 end,
}, "Owner")
eq(fx.Open("solo"), true)
ns.Hub.Refresh(); env.RunTimers()
eq(refreshed, 1, "a refresh calls the current section's refresh")
fx.SetRunning("Owner", false)
ns.Hub.Refresh(); env.RunTimers()
eq(ns.Hub.IsShown(), false, "with no visible section left the hub hides")
eq(refreshed, 1, "and no refresh runs on the hidden section")
env.Restore()
