local _, ns = ...

local Wp = ns.Waypoints
local game = ns.GameProvider

local REASON = "Install EllesmereUI (QoL) and turn on its Waypoint Arrow."

Wp.Register({
    key = "ellesmereui", label = "EllesmereUI arrow", arrowName = "EllesmereUI", order = 3,
    caps = { marks = false, arrow = true, arrival = true },
    available = function()
        local addons = _G.C_AddOns
        if type(addons) == "table" and addons.IsAddOnLoaded and addons.IsAddOnLoaded("EllesmereUIQoL") then
            return game.available()
        end
        return false, REASON, true
    end,
    show = game.show,
    valid = game.valid,
    remove = game.remove,
    clearArrow = game.clearArrow,
    arrowEmpty = game.arrowEmpty,
    watch = game.watch,
})
