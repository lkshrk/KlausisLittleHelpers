local root, input = ...
local ns = {}
local function Load(path) assert(loadfile(root .. "/" .. path))("KLH", ns) end
ns.IS_FOREVER = true
ns.Data = {}
Load("Data/ZoneGates.lua")
Load("Data/Maps/Terrain.lua")
Load("Features/TurnInRoute/RouteTerrainGrid.lua")
Load("Features/TurnInRoute/RouteTerrainField.lua")
Load("Features/TurnInRoute/RouteTerrainNear.lua")
Load("Features/TurnInRoute/RouteTerrain.lua")
local RT, RG, gates = ns.RouteTerrain, ns.RouteTerrainGrid, ns.Data.ZoneGates
local data = dofile(input)

local byInstance = {}
for ui, c in pairs(ns.Terrain) do byInstance[c.instance] = { ui = ui, c = c } end
for _, t in pairs(byInstance) do
    local c = t.c
    t.info = RT.Info(c, gates, data.gates)
    t.cells, t.sx, t.sy, t.main = {}, {}, {}, {}
    for row = 0, c.rows - 1 do
        for col = 0, c.cols - 1 do
            local id = RG.At(c, row, col)
            if id ~= 0 then
                t.cells[id] = (t.cells[id] or 0) + 1
                t.sx[id] = (t.sx[id] or 0) + col
                t.sy[id] = (t.sy[id] or 0) + row
            end
        end
    end
    for region, zone in ipairs(c.zones) do
        local best = t.main[zone]
        if t.info.live[region] and zone ~= 0 and (not best or (t.cells[region] or 0) > (t.cells[best] or 0)) then
            t.main[zone] = region
        end
    end
    for region in ipairs(c.zones) do
        local n = t.cells[region] or 1
        io.write(("R\t%d\t%d\t%d\t%d\t%s\t%.0f\t%.0f\n"):format(c.instance, region, c.zones[region], t.cells[region] or 0,
            t.info.live[region] and "live" or "dead",
            c.left - ((t.sx[region] or 0) / n + 0.5) * c.cell, c.top - ((t.sy[region] or 0) / n + 0.5) * c.cell))
    end
end

for _, p in ipairs(data.points) do
    local instance, own, x, y = p[1], p[2], p[3], p[4]
    local t = byInstance[instance]
    local c, info = t.c, t.info
    local raw = RT.Region(c, x, y)
    local state, bound
    if gates.zones[own] and not info.zones[own] then
        state = "city"
    elseif raw and info.live[raw] then
        state = (t.main[c.zones[raw]] == raw or c.zones[raw] == 0) and "main" or "other"
    else
        bound = RT.Region(c, x, y, function(id) return info.live[id] and c.zones[id] == own end, RT.REBIND)
        state = (raw and "dead" or "none") .. (bound and "+rebound" or "")
    end
    io.write(("P\t%d\t%s\t%d\t%d\n"):format(p[5], state, raw or 0, bound or 0))
end
