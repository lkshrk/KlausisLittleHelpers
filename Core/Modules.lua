local _, ns = ...

local PREFIX = "KlausisLittleHelpers_"
local tried = {}

--- Loads the load-on-demand folder KlausisLittleHelpers_<name> once; returns whether it is there.
function ns.LoadModule(name)
    if tried[name] ~= nil then return tried[name] end
    local load = _G.C_AddOns and _G.C_AddOns.LoadAddOn
    if not load then return false end
    local good, reason = load(PREFIX .. name)
    tried[name] = good == true
    if not tried[name] then
        ns.Print(PREFIX .. name .. " could not be loaded: " .. tostring(_G["ADDON_" .. tostring(reason)] or reason) .. ".")
    end
    return tried[name]
end
