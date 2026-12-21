local _, ns = ...

local RT = {}
ns.RouteTerrain = RT
local RG, RF, RN = ns.RouteTerrainGrid, ns.RouteTerrainField, ns.RouteTerrainNear

RT.SNAP = 3
RT.GATE_RANGE = 1000
RT.DETOUR = 1.15
RT.FIELD_DETOUR = 1.08
RT.LONG_SWIM = 150
RT.REBIND = 8

local infoOf = setmetatable({}, { __mode = "k" })
local indexOf = setmetatable({}, { __mode = "k" })
local fixedOf = setmetatable({}, { __mode = "k" })
local reachOf = setmetatable({}, { __mode = "k" })

function RT.Region(c, x, y, accept, reach)
    local row, col = RG.Cell(c, x, y)
    for radius = 0, reach or RT.SNAP do
        local best, bestD
        for dr = -radius, radius do
            for dc = -radius, radius do
                if math.max(math.abs(dr), math.abs(dc)) == radius then
                    local id, d = RG.At(c, row + dr, col + dc), dr * dr + dc * dc
                    if id ~= 0 and (not bestD or d < bestD) and (not accept or accept(id)) then best, bestD = id, d end
                end
            end
        end
        if best then return best end
    end
    return nil
end

local function PairKey(a, b)
    if a > b then a, b = b, a end
    return a * 100000 + b
end

local function Closed(c, listed)
    local zones, touch, closed = c.zones, {}, {}
    local function Touch(a, b)
        if zones[a] == 0 and zones[b] ~= 0 then
            touch[a] = touch[a] or {}
            touch[a][zones[b]] = true
        end
    end
    for _, p in ipairs(c.portals) do Touch(p[1], p[2]); Touch(p[2], p[1]) end
    for _, l in ipairs(c.links) do Touch(l[1], l[2]); Touch(l[2], l[1]) end
    for region, set in pairs(touch) do
        for za in pairs(set) do
            for zb in pairs(set) do
                if za < zb and not listed[PairKey(za, zb)] then closed[region] = true end
            end
        end
    end
    return closed
end

local function GatePoints(c, points)
    local byPair, sum = {}, 0
    for _, g in ipairs(points or {}) do
        if g.instance == c.instance then
            local key = PairKey(g.zones[1], g.zones[2])
            byPair[key] = byPair[key] or {}
            byPair[key][#byPair[key] + 1] = g
            byPair[key].river = byPair[key].river or g.river
            sum = sum + key + g.wx * 3 + g.wy * 7 + (g.river and 1 or 0)
        end
    end
    return byPair, sum + RT.GATE_RANGE + RT.LONG_SWIM / 1000
end

local function GateYards(gatesOf, x, y)
    local best
    for _, g in ipairs(gatesOf) do
        local dx, dy = g.wx - x, g.wy - y
        local d = math.sqrt(dx * dx + dy * dy)
        if not best or d < best then best = d end
    end
    return best
end

function RT.Info(c, gates, points)
    local byPair, sum = GatePoints(c, points)
    local info = infoOf[c]
    if info and info.gates == gates and info.sum == sum then return info end
    local zones, listed = c.zones, {}
    for _, g in ipairs(gates and gates.list or {}) do listed[PairKey(g.a, g.b)] = true end
    local closed = Closed(c, listed)
    info = { gates = gates, sum = sum, portals = {}, links = {}, live = {}, zones = {}, joined = {} }
    local function Open(a, b)
        local za, zb = zones[a], zones[b]
        if za == 0 and zb == 0 then return false end
        if za == 0 or zb == 0 then return not (closed[a] or closed[b]) end
        return za == zb or listed[PairKey(za, zb)] == true
    end
    local function Use(set, i, a, b)
        set[i], info.live[a], info.live[b] = true, true, true
        if zones[a] ~= 0 and zones[b] ~= 0 then info.joined[PairKey(zones[a], zones[b])] = true end
    end
    for i, l in ipairs(c.links) do
        if Open(l[1], l[2]) then Use(info.links, i, l[1], l[2]) end
    end
    local linked = {}
    for key in pairs(info.joined) do linked[key] = true end
    local function Water(i)
        local water = c.swim and c.swim[i]
        return water and water[1] + water[2] or 0
    end
    local far, near, short, atGate = {}, {}, {}, {}
    for i, p in ipairs(c.portals) do
        if Open(p[1], p[2]) then
            local key = PairKey(zones[p[1]], zones[p[2]])
            local yards = byPair[key] and GateYards(byPair[key], p[3], p[4])
            if yards and yards > RT.GATE_RANGE and not byPair[key].river then
                if not (far[key] and far[key].yards <= yards) then far[key] = { yards = yards, portal = i } end
            else
                near[#near + 1] = i
                if Water(i) <= RT.LONG_SWIM then short[key] = true end
                if yards and not (atGate[key] and atGate[key].yards <= yards) then atGate[key] = { yards = yards, portal = i } end
            end
        end
    end
    local long, root = {}, {}
    local function Root(r)
        while root[r] do r = root[r] end
        return r
    end
    local function Join(a, b)
        a, b = Root(a), Root(b)
        if a ~= b then root[a] = b end
        return a ~= b
    end
    for i in pairs(info.links) do Join(c.links[i][1], c.links[i][2]) end
    for _, i in ipairs(near) do
        local p = c.portals[i]
        local key = PairKey(zones[p[1]], zones[p[2]])
        local spare = linked[key] or (short[key] and not (atGate[key] and atGate[key].portal == i))
        if spare and Water(i) > RT.LONG_SWIM then
            long[#long + 1] = i
        else
            Use(info.portals, i, p[1], p[2])
            Join(p[1], p[2])
        end
    end
    table.sort(long, function(a, b)
        local wa, wb = Water(a), Water(b)
        if wa ~= wb then return wa < wb end
        return a < b
    end)
    for _, i in ipairs(long) do
        local p = c.portals[i]
        if Join(p[1], p[2]) then Use(info.portals, i, p[1], p[2]) end
    end
    for key, nearest in pairs(far) do
        local p = c.portals[nearest.portal]
        if not info.joined[key] then Use(info.portals, nearest.portal, p[1], p[2]) end
    end
    for region in pairs(info.live) do
        if zones[region] ~= 0 then info.zones[zones[region]] = true end
    end
    infoOf[c] = info
    return info
end

function RT.Joins(info, a, b)
    return info.joined[PairKey(a, b)] == true
end

local function ZoneList(c, ...)
    local out = {}
    for _, region in ipairs({ ... }) do
        local zone = c.zones[region]
        if zone ~= 0 and out[1] ~= zone then out[#out + 1] = zone end
    end
    return out
end

local function AddNodes(vertices, c, info)
    local function Node(kind, name, node, x, y, ...)
        local v = { kind = kind, name = name, node = node, wx = x, wy = y, instance = c.instance,
            terrain = c, regions = { ... }, zones = ZoneList(c, ...) }
        vertices[#vertices + 1] = v
        return v
    end
    for i, p in ipairs(c.portals) do
        if info.portals[i] then Node("portal", "Path", i, p[3], p[4], p[1], p[2]).swim = c.swim and c.swim[i] end
    end
    for i, l in ipairs(c.links) do
        if info.links[i] then
            local a, b = Node("link", l[8], -i, l[3], l[4], l[1]), Node("link", l[8], -i, l[5], l[6], l[2])
            a.other, b.other, a.cost, b.cost = b, a, l[7], l[7]
        end
    end
end

local function Fixed(c, v)
    local index = fixedOf[c]
    if not index then
        index = { taxi = {}, at = {} }
        for k, p in ipairs(c.fixed or {}) do
            if p[3] ~= 0 then index.taxi[p[3]] = k else index.at[p[1] .. ":" .. p[2]] = k end
        end
        fixedOf[c] = index
    end
    local k = v.kind == "taxi" and index.taxi[v.id] or index.at[v.wx .. ":" .. v.wy]
    return k and #c.portals + k
end

-- A vertex whose own zone is gated but has no connected region (a city on building models) keeps the zone rules.
function RT.Bind(vertices, terrains, gates, points)
    local infos = {}
    RN.Begin()
    for instance, c in pairs(terrains) do infos[instance] = RT.Info(c, gates, points) end
    for i = 1, #vertices do
        ns.Async.Yield()
        local v = vertices[i]
        local c, info = terrains[v.instance], infos[v.instance]
        if c and v.wx and v.wy then
            local own = v.zones and v.zones[1]
            if not (own and gates and gates.zones[own] and not info.zones[own]) then
                local region = RT.Region(c, v.wx, v.wy)
                if own and not (region and info.live[region]) then
                    region = RT.Region(c, v.wx, v.wy, function(id) return info.live[id] and c.zones[id] == own end, RT.REBIND)
                end
                if region and info.live[region] then
                    v.regions, v.terrain, v.zones = { region }, c, ZoneList(c, region)
                    v.fixed = Fixed(c, v)
                end
            end
        end
    end
    local instances = {}
    for instance in pairs(terrains) do instances[#instances + 1] = instance end
    table.sort(instances)
    for _, instance in ipairs(instances) do AddNodes(vertices, terrains[instance], infos[instance]) end
    return infos
end

function RT.BindGate(gate, c, info)
    local region = RT.Region(c, gate.wx, gate.wy, function(id)
        local zone = c.zones[id]
        return info.live[id] and (zone == gate.zones[1] or zone == gate.zones[2])
    end)
    if region then gate.regions, gate.terrain = { region }, c end
end

local function Between(c, region, a, b)
    local entry = c.dist[region]
    if not entry then return nil end
    local index = indexOf[c]
    if not index then
        index = {}
        indexOf[c] = index
    end
    local pos = index[region]
    if not pos then
        pos = {}
        for i, ref in ipairs(entry[1]) do pos[ref] = i end
        index[region] = pos
    end
    local i, j = pos[a], pos[b]
    if not (i and j) or i == j then return nil end
    if i > j then i, j = j, i end
    return entry[2][(i - 1) * #entry[1] - i * (i - 1) / 2 + (j - i)]
end

local function Reach(v, region)
    local kept = reachOf[v]
    if not kept or kept.x ~= v.wx or kept.y ~= v.wy or kept.terrain ~= v.terrain then
        kept = { x = v.wx, y = v.wy, terrain = v.terrain }
        reachOf[v] = kept
    end
    if kept[region] == nil then kept[region] = RF.Reach(v.terrain, region, v.wx, v.wy) or false end
    return kept[region]
end

-- A field is too coarse for a stop within one block of the node, so the line estimate caps it there.
local function ToNode(c, region, node, v, line, straight)
    local values, pos = Reach(v, region), RF.Index(c, region, node)
    local yards = values and pos and values[pos]
    if not yards then return line end
    if straight < RF.Size(c) and line < yards then yards = line end
    return math.max(yards, straight)
end

-- The portal surcharge and the sampled swim cover the same water, so the larger one counts, never both.
local function Estimate(c, region, va, na, vb, nb, shore)
    local wet, straight = RG.Line(c, region, va.wx, va.wy, vb.wx, vb.wy)
    local extra = math.max(wet * RG.SWIM_EXTRA, shore)
    local line = straight * RT.DETOUR + extra
    if na and not nb then return ToNode(c, region, na, vb, line, straight) end
    if nb and not na then return ToNode(c, region, nb, va, line, straight) end
    local a, b = not na and Reach(va, region), not nb and Reach(vb, region)
    if not (a and b) then return line end
    local open = straight * RT.FIELD_DETOUR + extra
    if not (na or nb) and straight < RN.RANGE then
        local near = RN.Yards(c, region, va.wx, va.wy, vb.wx, vb.wy)
        if near then return math.max(near, straight) end
        if near == false then return open end
    end
    return math.max(open, RF.Apart(a, b))
end

function RT.Walk(va, vb)
    local ra, rb = va.regions, vb.regions
    if not (ra and rb) then return nil end
    if va.terrain ~= vb.terrain then return false end
    if va.other == vb then return va.cost end
    local best
    for i, r in ipairs(ra) do
        for j, s in ipairs(rb) do
            if r == s then
                local na, nb = va.node or va.fixed, vb.node or vb.fixed
                local yards = na and nb and Between(va.terrain, r, na, nb)
                if not yards then
                    yards = Estimate(va.terrain, r, va, na, vb, nb, (va.swim and va.swim[i] or 0) + (vb.swim and vb.swim[j] or 0))
                end
                if not best or yards < best then best = yards end
            end
        end
    end
    return best or false
end
