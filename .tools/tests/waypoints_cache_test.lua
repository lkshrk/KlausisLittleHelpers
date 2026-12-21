addon("Core/Waypoints.lua")
addon("Core/Guidance/TomTom.lua")
local Wp = ns.Waypoints
ns.GetSettings = function() return { provider = "auto" } end

local saved = {}
for _, k in ipairs({ "TomTom", "C_AddOns" }) do saved[k] = { rawget(_G, k) } end
local version = "v4.5.0-release"
_G.C_AddOns = { IsAddOnLoaded = function() return true end, GetAddOnMetadata = function() return version end }
local tomtom = {}
for _, m in ipairs({ "AddWaypoint", "RemoveWaypoint", "IsValidWaypoint", "DefaultCallbacks", "SetCrazyArrow",
    "ClearCrazyArrowPoint", "IsCrazyArrowEmpty", "RegisterCallback" }) do tomtom[m] = function() end end
_G.TomTom = tomtom

local reads = 0
local function Spec(key, order, up)
    local spec = { key = key, label = key, caps = {}, available = function() return up end, show = function() end,
        remove = function() end, valid = function() end, clearArrow = function() end, arrowEmpty = function() end }
    return setmetatable(spec, { __index = function(_, field) if field == "order" then reads = reads + 1; return order end end })
end
Wp.Register(Spec("late", 9, false))
Wp.Register(Spec("early", 3, false))

eq(Wp.Provider().key, "tomtom", "TomTom 4.5.0 resolves")
local matches, find = 0, string.match
rawset(string, "match", function(...) matches = matches + 1; return find(...) end)
for _ = 1, 20 do Wp.Provider() end
rawset(string, "match", find)
eq(matches, 0, "a known TomTom version is not parsed again")
reads = 0
for _ = 1, 20 do Wp.Providers() end
eq(reads, 0, "the providers are sorted once, not on every call")
local keys = {}
for _, row in ipairs(Wp.Providers()) do keys[#keys + 1] = row.key end
eq(table.concat(keys, ","), "tomtom,early,late", "in their order")

Wp.Register(Spec("first", 0, true))
keys = {}
for _, row in ipairs(Wp.Providers()) do keys[#keys + 1] = row.key end
eq(table.concat(keys, ","), "first,tomtom,early,late", "a provider registered later takes its place")
eq(Wp.Provider().key, "first", "and resolves by its order")
Wp.Register(Spec("first", 0, false))

version = "v4.3.9-release"
eq(Wp.Provider(), nil, "a TomTom too old for KLH is refused")
version = "v4.4.0-release"
eq(Wp.Provider().key, "tomtom", "and a new version string is checked again")
version = nil
eq(Wp.Provider(), nil, "no version, no TomTom")

for k, v in pairs(saved) do _G[k] = v[1] end
