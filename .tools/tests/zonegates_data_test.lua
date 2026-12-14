addon("Features/Books/Data/Books.lua")
addon("Data/ZoneGates.lua")
local G = ns.Data.ZoneGates
ok(type(G) == "table", "ZoneGates data")
ok(G.continents[1414] == "Kalimdor" and G.continents[1415] == "Eastern Kingdoms", "continents")

for id, z in pairs(G.zones) do
    ok(type(z.name) == "string" and z.name ~= "", "zone name " .. id)
    ok(G.continents[z.continent], "zone continent " .. id)
end

local seen, gated, pairsSeen = {}, {}, {}
for i, g in ipairs(G.list) do
    local tag = "gate " .. i .. " " .. tostring(g.name)
    for _, key in ipairs({ "a", "b", "mapID", "x", "y" }) do
        ok(type(g[key]) == "number", key .. " number " .. tag)
    end
    ok(type(g.name) == "string" and g.name ~= "", "name " .. tag)
    ok(not g.name:find("[\128-\255]"), "ascii " .. tag)
    ok(g.river == nil or g.river == true, "river flag " .. tag)
    ok(g.a ~= g.b, "two zones " .. tag)
    ok(g.mapID == g.a or g.mapID == g.b, "mapID is a or b " .. tag)
    ok(g.x > 0 and g.x < 1 and g.y > 0 and g.y < 1, "range " .. tag)
    ok(G.zones[g.a] and G.zones[g.b], "zones listed " .. tag)
    if G.zones[g.a] and G.zones[g.b] then
        eq(G.zones[g.a].continent, G.zones[g.b].continent, "same continent " .. tag)
    end
    local lo, hi = math.min(g.a, g.b), math.max(g.a, g.b)
    local key = lo .. ":" .. hi .. ":" .. tostring(g.name)
    ok(not seen[key], "unique " .. tag)
    seen[key] = true
    gated[g.a], gated[g.b] = true, true
    pairsSeen[lo .. ":" .. hi] = true
end

for id in pairs(G.zones) do ok(gated[id], "zone has a gate " .. id) end

for id, z in pairs(ns.Data.Books.zones) do
    if z.continent == 1414 or z.continent == 1415 then
        ok(G.zones[id], "books zone gated " .. id)
    end
end

local function Components(data)
    local links = {}
    for id in pairs(data.zones) do links[id] = {} end
    for _, g in ipairs(data.list) do
        if links[g.a] and links[g.b] then
            links[g.a][g.b], links[g.b][g.a] = true, true
        end
    end
    local compOf, comps = {}, {}
    local ids = {}
    for id in pairs(data.zones) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, start in ipairs(ids) do
        if not compOf[start] then
            local comp = { continent = data.zones[start].continent, members = {} }
            comps[#comps + 1] = comp
            local queue = { start }
            compOf[start] = comp
            while #queue > 0 do
                local id = table.remove(queue)
                comp.members[#comp.members + 1] = id
                for other in pairs(links[id]) do
                    if not compOf[other] then
                        compOf[other] = comp
                        queue[#queue + 1] = other
                    end
                end
            end
            table.sort(comp.members)
        end
    end
    return comps
end

local function ConnectivityProblems(data, exceptions)
    local problems, used = {}, {}
    local byContinent = {}
    for _, comp in ipairs(Components(data)) do
        local key = table.concat(comp.members, ",")
        if exceptions[key] then
            used[key] = true
        else
            local list = byContinent[comp.continent] or {}
            byContinent[comp.continent] = list
            list[#list + 1] = key
        end
    end
    for continent, list in pairs(byContinent) do
        if #list > 1 then
            table.sort(list)
            problems[#problems + 1] = "continent " .. continent .. " split: " .. table.concat(list, " | ")
        end
    end
    for key in pairs(exceptions) do
        if not used[key] then problems[#problems + 1] = "stale exception " .. key end
    end
    return problems
end

local islands = { ["1438,1457"] = "Teldrassil and Darnassus: island, boat only" }
for key, reason in pairs(islands) do ok(reason ~= "", "island reason " .. key) end
local problems = ConnectivityProblems(G, islands)
eq(#problems, 0, "connected continents: " .. table.concat(problems, "; "))

local function Without(name)
    local copy = { zones = G.zones, list = {} }
    for _, g in ipairs(G.list) do
        if g.name ~= name then copy.list[#copy.list + 1] = g end
    end
    return copy
end
local seeded = ConnectivityProblems(Without("Silithus pass"), islands)
eq(#seeded, 1, "seeded split found")
ok(seeded[1] and seeded[1]:find("continent 1414 split", 1, true), "seeded split names Kalimdor")
local staleIslands = { ["1438,1457"] = islands["1438,1457"], ["1451"] = "seeded stale" }
local stale = ConnectivityProblems(G, staleIslands)
eq(#stale, 1, "seeded stale exception found")
ok(stale[1] and stale[1]:find("stale exception 1451", 1, true), "stale exception named")
local joined = { zones = G.zones, list = { { a = 1438, b = 1439 } } }
for _, g in ipairs(G.list) do joined.list[#joined.list + 1] = g end
local joinedProblems = ConnectivityProblems(joined, islands)
eq(#joinedProblems, 1, "island joined to the mainland makes its exception stale")

local function Pair(a, b) return pairsSeen[math.min(a, b) .. ":" .. math.max(a, b)] end
ok(Pair(1449, 1446), "Un'Goro - Tanaris")
ok(Pair(1446, 1441), "Tanaris - Thousand Needles")
ok(Pair(1444, 1441), "Feralas - Thousand Needles")
ok(not Pair(1449, 1441), "no Un'Goro - Thousand Needles")
local rivers = {}
for _, g in ipairs(G.list) do if g.river then rivers[#rivers + 1] = g.name end end
table.sort(rivers)
eq(table.concat(rivers, ", "), "Duskwood river swim, Southfury River bridge", "the borders that are a river all along")
