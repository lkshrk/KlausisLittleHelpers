local VERSION = "v4.5.0-release"

return function(tomtom)
    _G.C_AddOns = {
        IsAddOnLoaded = function() return true end,
        GetAddOnMetadata = function() return VERSION end,
    }
    local function Noop() end
    for _, m in ipairs({ "RemoveWaypoint", "SetCrazyArrow", "ClearCrazyArrowPoint", "RegisterCallback" }) do
        tomtom[m] = tomtom[m] or Noop
    end
    tomtom.WaypointExists = tomtom.WaypointExists or function() return false end
    tomtom.IsValidWaypoint = tomtom.IsValidWaypoint or function() return true end
    tomtom.IsCrazyArrowEmpty = tomtom.IsCrazyArrowEmpty or function() return true end
    tomtom.DefaultCallbacks = tomtom.DefaultCallbacks or function() return { distance = {} } end
    return tomtom
end
