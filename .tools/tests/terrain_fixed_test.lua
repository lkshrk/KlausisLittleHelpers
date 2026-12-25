addon("Data/Maps/Terrain.lua")
addon("Data/TaxiPaths.lua")
addon("Data/Teleports.lua")
local REGENERATE = "; regenerate with: python3 -I scripts/terrain/terrain.py"

local function Check(terrain, paths, transports, teleports)
    local problems, taxi, places = {}, {}, {}
    local function Problem(text) problems[#problems + 1] = text .. REGENERATE end
    for _, c in pairs(terrain) do
        for _, f in ipairs(c.fixed) do
            if f[3] ~= 0 then taxi[f[3]] = c.instance else places[c.instance .. ":" .. f[1] .. ":" .. f[2]] = false end
        end
    end
    local used, links = {}, {}
    for from, tos in pairs(paths) do
        for to in pairs(tos) do
            used[from], used[to] = true, true
            links[#links + 1] = { from, to }
        end
    end
    for id in pairs(taxi) do
        if not used[id] then Problem("Data/Maps/Terrain.lua has taxi node " .. id .. ", which Data/TaxiPaths.lua no longer names") end
    end
    for _, link in ipairs(links) do
        local a, b = link[1], link[2]
        if (taxi[a] == nil) ~= (taxi[b] == nil) then
            Problem("taxi node " .. (taxi[a] and b or a) .. " of Data/TaxiPaths.lua flies to a fixed point but is none itself")
        end
    end
    local function Place(instance, x, y, what)
        if instance ~= 0 and instance ~= 1 then return end
        local key = instance .. ":" .. x .. ":" .. y
        if places[key] == nil then Problem(what .. " at " .. x .. ", " .. y .. " is no fixed point of Data/Maps/Terrain.lua") end
        places[key] = true
    end
    for _, t in ipairs(transports) do
        for _, dock in ipairs(t.docks) do Place(dock[1], dock[2], dock[3], "a dock of Data/TaxiPaths.lua") end
    end
    for _, t in ipairs(teleports) do Place(t.instance, t.wx, t.wy, "the " .. t.name .. " landing of Data/Teleports.lua") end
    for key, seen in pairs(places) do
        if not seen then Problem("fixed point " .. key .. " of Data/Maps/Terrain.lua is no dock or landing any more") end
    end
    table.sort(problems)
    return problems
end

local problems = Check(ns.Terrain, ns.TaxiPaths, ns.Transports, ns.Teleports)
eq(#problems, 0, problems[1] or "the fixed points match Data/TaxiPaths.lua and Data/Teleports.lua")

local function Without(list, skip)
    local out = {}
    for i, v in ipairs(list) do if i ~= skip then out[#out + 1] = v end end
    return out
end
local function Seeded(change, what)
    local found = Check(change.terrain or ns.Terrain, change.paths or ns.TaxiPaths, change.transports or ns.Transports,
        change.teleports or ns.Teleports)
    ok(#found > 0 and found[1]:find("scripts/terrain/terrain.py", 1, true), "seeded: " .. what .. " is caught and names the command")
end
local moved = {}
for i, t in ipairs(ns.Teleports) do moved[i] = t end
moved[1] = { name = moved[1].name, instance = moved[1].instance, wx = moved[1].wx + 5, wy = moved[1].wy }
Seeded({ teleports = moved }, "a moved teleport landing")
local extra = Without(ns.Transports, 0)
extra[#extra + 1] = { docks = { { 1, 12345, 6789 } } }
Seeded({ transports = extra }, "a new dock")
Seeded({ transports = Without(ns.Transports, 1) }, "a removed transport")
local from, to
for a, tos in pairs(ns.TaxiPaths) do
    for b in pairs(tos) do from, to = from or a, to or b end
end
local grown = {}
for k, v in pairs(ns.TaxiPaths) do grown[k] = v end
grown[99999] = { [from] = ns.TaxiPaths[from][to] }
Seeded({ paths = grown }, "a new taxi node")
local dropped = {}
for k, v in pairs(ns.TaxiPaths) do
    if k ~= from then
        dropped[k] = {}
        for b, path in pairs(v) do if b ~= from then dropped[k][b] = path end end
    end
end
Seeded({ paths = dropped }, "a removed taxi node")
