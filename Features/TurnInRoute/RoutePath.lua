local _, ns = ...

local P = {}
ns.RoutePath = P
local RG, RC, RN = ns.RouteTerrainGrid, ns.RouteCities, ns.RouteTerrainNear

P.BUDGET = 3000
P.WEIGHT = 1.25
P.OFF = 8
P.SWIM = 1.48
P.NEAR = 1
P.REACH = 8
P.WALL = 30
P.LAYER = 4096
P.OVER = 1.3
P.FINE = 600
P.MARGIN = 6
P.ROAD = 0.6
P.ROADS = 8

local abs, max, min, floor, huge = math.abs, math.max, math.min, math.floor, math.huge
local FACTOR = { [0] = 1, P.SWIM, P.OFF }
local ROAD = -1
local cache = setmetatable({}, { __mode = "k" })
P.searched = 0

local function Terrain(instance)
    if not ns.Terrain then ns.LoadModule("Maps") end
    for _, c in pairs(ns.Terrain or {}) do
        if type(c) == "table" and c.instance == instance then return c end
    end
    return nil
end

local function Near(c, x, y)
    local row, col = RG.Cell(c, x, y)
    local set, any = {}, false
    for reach = P.NEAR, P.REACH do
        for dr = -reach, reach do
            for dc = -reach, reach do
                local id = RG.At(c, row + dr, col + dc)
                if id ~= 0 then set[id], any = true, true end
            end
        end
        if any then break end
    end
    return set
end

local function Allowed(c, a, b)
    local setA, setB = Near(c, a.wx, a.wy), Near(c, b.wx, b.wy)
    local both = {}
    for id in pairs(setA) do
        if setB[id] then both[id] = true end
    end
    if next(both) then return both end
    for id in pairs(setB) do setA[id] = true end
    return setA
end

-- Deep water has no region but is swum, so it counts as water, not as ground off the region.
local function Class(c, allowed, row, col)
    local id = RG.At(c, row, col)
    if RG.Wet(c, row, col) and (id == 0 or allowed[id]) then return 1 end
    return allowed[id] and 0 or 2
end

local function Push(hd, hv, n, d, v)
    n = n + 1
    local i = n
    while i > 1 do
        local parent = floor(i / 2)
        if hd[parent] <= d then break end
        hd[i], hv[i] = hd[parent], hv[parent]
        i = parent
    end
    hd[i], hv[i] = d, v
    return n
end

local function Pop(hd, hv, n)
    local d, v = hd[1], hv[1]
    local ld, lv = hd[n], hv[n]
    n = n - 1
    local i = 1
    while true do
        local child = i * 2
        if child > n then break end
        if child < n and hd[child + 1] < hd[child] then child = child + 1 end
        if hd[child] >= ld then break end
        hd[i], hv[i] = hd[child], hv[child]
        i = child
    end
    hd[i], hv[i] = ld, lv
    return d, v, n
end

-- `Move(row, col, toRow, toCol, length)` gives a step's cost in cells and its grade, or nil off the grid; a row holds its layer as a multiple of P.LAYER.
function P.Begin(cols, ar, ac, br, bc, Move, layers, limit, low)
    local from = ar * cols + ac
    local s = { cols = cols, goal = br * cols + bc, br = br, bc = bc, Move = Move, layers = layers or 1, limit = limit or P.BUDGET,
        weight = P.WEIGHT * (low or 1),
        cost = { [from] = 0 }, came = {}, closed = {}, hd = {}, hv = {}, settled = 0 }
    s.n = Push(s.hd, s.hv, 0, 0, from)
    return s
end

-- Settles at most `slice` cells: the cells of the way, false when there is none within the limit, nil when not done yet.
function P.Run(s, slice)
    local LAYER, cols, Move, br, bc = P.LAYER, s.cols, s.Move, s.br, s.bc
    local cost, came, closed, hd, hv, n, weight = s.cost, s.came, s.closed, s.hd, s.hv, s.n, s.weight
    local spent, Yield = 0, ns.Async.Yield
    while n > 0 do
        s.n = n
        Yield()
        if spent >= slice then
            s.n = n
            return nil
        end
        local _, at
        _, at, n = Pop(hd, hv, n)
        if at == s.goal then
            local cells = {}
            while at do
                table.insert(cells, 1, at)
                at = came[at]
            end
            return cells
        end
        if not closed[at] then
            closed[at] = true
            spent, s.settled, P.searched = spent + 1, s.settled + 1, P.searched + 1
            if s.settled > s.limit then break end
            local row, col = floor(at / cols), at % cols
            local base = cost[at]
            for layer = 0, s.layers - 1 do
                for dr = -1, 1 do
                    for dc = -1, 1 do
                        local r, k = row % LAYER + dr + layer * LAYER, col + dc
                        local to = r * cols + k
                        if to ~= at and r >= 0 and k >= 0 and k < cols and not closed[to] then
                            local step = Move(row, col, r, k, dr ~= 0 and dc ~= 0 and 1.4142 or 1)
                            local g = step and base + step
                            if g and g < (cost[to] or huge) then
                                cost[to], came[to] = g, at
                                local dy, dx = abs(br % LAYER - r % LAYER), abs(bc - k)
                                n = Push(hd, hv, n, g + weight * (max(dx, dy) + 0.4142 * min(dx, dy)), to)
                            end
                        end
                    end
                end
            end
        end
    end
    s.n = 0
    return false
end

local function Search(cols, ar, ac, br, bc, Move, layers, limit, low)
    return P.Run(P.Begin(cols, ar, ac, br, bc, Move, layers, limit, low), huge) or nil
end

local function Sight(ar, ac, br, bc, worst, Move)
    if floor(ar / P.LAYER) ~= floor(br / P.LAYER) then return false end
    local n = max(abs(br - ar), abs(bc - ac)) * 2
    local row, col = ar, ac
    for k = 1, n do
        local t = k / n
        local r, c = floor(ar + (br - ar) * t + 0.5), floor(ac + (bc - ac) * t + 0.5)
        if r ~= row or c ~= col then
            local step, grade = Move(row, col, r, c, 1)
            if not step or grade > worst then return false end
            row, col = r, c
        end
    end
    return true
end

-- A straight piece replaces only a run of steps of one grade, and crosses nothing worse than that grade.
function P.Pull(cols, cells, Move, Seen)
    Seen = Seen or Move
    local grade = { 0 }
    for i = 2, #cells do
        local a, b = cells[i - 1], cells[i]
        grade[i] = select(2, Move(floor(a / cols), a % cols, floor(b / cols), b % cols, 1))
    end
    local kept, i = { cells[1] }, 1
    while i < #cells do
        local ar, ac = floor(cells[i] / cols), cells[i] % cols
        local j, run = i + 1, grade[i + 1]
        while j < #cells and grade[j + 1] == run do
            local id = cells[j + 1]
            if not Sight(ar, ac, floor(id / cols), id % cols, run, Seen) then break end
            j = j + 1
        end
        kept[#kept + 1] = cells[j]
        i = j
    end
    return kept
end

function P.Ground(c, a, b, out)
    local ar, ac = RG.Cell(c, a.wx, a.wy)
    local br, bc = RG.Cell(c, b.wx, b.wy)
    if ar == br and ac == bc then return true end
    local allowed = Allowed(c, a, b)
    local roads = RG.Roads(c, min(ar, br) - P.ROADS, min(ac, bc) - P.ROADS, max(ar, br) + P.ROADS, max(ac, bc) + P.ROADS)
    local function Move(_, _, row, col, length)
        if row >= c.rows then return nil end
        local grade = Class(c, allowed, row, col)
        if roads and grade == 0 and RG.Road(c, row, col) then return length * P.ROAD, ROAD end
        return length * FACTOR[grade], grade
    end
    -- A straightened road piece may cut a corner by one cell.
    local function Beside(_, _, row, col, length)
        local step, grade = Move(nil, nil, row, col, length)
        if roads and grade == 0 then
            for dr = -1, 1 do
                for dc = -1, 1 do
                    if RG.Road(c, row + dr, col + dc) then return step, ROAD end
                end
            end
        end
        return step, grade
    end
    local cells = roads and Search(c.cols, ar, ac, br, bc, Move, 1, nil, P.ROAD)
    if not cells then
        roads = false
        cells = Search(c.cols, ar, ac, br, bc, Move)
    end
    if not cells then return false end
    cells = P.Pull(c.cols, cells, Move, Beside)
    for i = 2, #cells - 1 do
        out[#out + 1] = c.left - (cells[i] % c.cols + 0.5) * c.cell
        out[#out + 1] = c.top - (floor(cells[i] / c.cols) + 0.5) * c.cell
    end
    return true
end

-- 0 = walkable on the fine mask or a road cell (a bridge is a model, not ground), 1 = water, 2 = neither; a piece is searched again only inside its own box.
local function Fine(c, r0, c0, r1, c1)
    local per = c.fine.per
    return function(_, _, row, col, length)
        if row < r0 or row > r1 or col < c0 or col > c1 then return nil end
        if RN.Open(c, row, col) or RG.Road(c, floor(row / per), floor(col / per)) then return length, 0 end
        if RG.Wet(c, floor(row / per), floor(col / per)) then return length * P.SWIM, 1 end
        return length * P.OFF, 2
    end
end

-- One call spends about P.FINE settled cells; the pieces it did not reach stay marked for the next call.
local function Refine(points)
    local out, ground, jobs, spent, more = { points[1], points[2] }, {}, {}, 0, nil
    for i = 3, #points - 1, 2 do
        local c, job = points.ground[i], points.jobs[i]
        if job then
            local before, line = P.searched, nil
            if spent < P.FINE then line = P.CityRun(job, P.FINE - spent) end
            spent = spent + P.searched - before
            if line == nil then
                jobs[#out + 1], more = job, true
            elseif line == false then
                points.rough = true
            else
                for _, v in ipairs(line) do out[#out + 1] = v end
            end
        elseif c and spent >= P.FINE then
            ground[#out + 1], more = c, true
        elseif c then
            local size, cols = c.cell / c.fine.per, c.cols * c.fine.per
            local ar, ac = floor((c.top - out[#out]) / size), floor((c.left - out[#out - 1]) / size)
            local br, bc = floor((c.top - points[i + 1]) / size), floor((c.left - points[i]) / size)
            local Move = Fine(c, min(ar, br) - P.MARGIN, min(ac, bc) - P.MARGIN, max(ar, br) + P.MARGIN, max(ac, bc) + P.MARGIN)
            if (ar ~= br or ac ~= bc) and not Sight(ar, ac, br, bc, 1, Move) then
                local before = P.searched
                local cells = Search(cols, ar, ac, br, bc, Move, 1, P.FINE)
                spent = spent + P.searched - before
                cells = cells and P.Pull(cols, cells, Move) or {}
                for k = 2, #cells - 1 do
                    out[#out + 1] = c.left - (cells[k] % cols + 0.5) * size
                    out[#out + 1] = c.top - (floor(cells[k] / cols) + 0.5) * size
                end
            end
        end
        out[#out + 1], out[#out + 2] = points[i], points[i + 1]
    end
    out.rough, out.ground, out.jobs, out.coarse = points.rough, ground, jobs, more
    return out
end

local function CityOf(a, b, instance)
    if not ns.Terrain then ns.LoadModule("Maps") end
    local cities = ns.Data and ns.Data.Cities
    if not (cities and RC and a.zones and b.zones) then return nil end
    for _, z in ipairs(a.zones) do
        local city = cities[z]
        if city and city.instance == instance then
            for _, y in ipairs(b.zones) do
                if y == z then return city end
            end
        end
    end
    return nil
end

local function Build(step)
    local path, instance = step.path, step.from.instance
    local out = { path[1].wx, path[1].wy }
    local found, rough, ground, jobs = false, false, {}, {}
    for i = 2, #path do
        local a, b = path[i - 1], path[i]
        if b.link then
            found = true
        else
            local city = CityOf(a, b, instance)
            local c = not city and a.ground and b.ground and Terrain(instance)
            if city or c then
                local built
                local first = #out + 1
                if city then built = P.CityBegin(city, a, b) else built = P.Ground(c, a, b, out) end
                if built then found = true else rough = true end
                if city and built and built ~= true then jobs[first], out.coarse = built, true end
                if built and c and c.fine and RN then
                    for at = first, #out + 1, 2 do ground[at] = c end
                    out.coarse = true
                end
            end
        end
        out[#out + 1] = b.wx
        out[#out + 1] = b.wy
    end
    if not (found or rough or #path > 2) then return false end
    out.rough, out.ground, out.jobs = rough or nil, ground, jobs
    return out
end

-- Returns world x, y pairs along the priced walk; false = nothing better than the two ends; nil = not built yet.
-- Built over several calls: first along the 33-yard cells, then, while `coarse` is set, the city pieces and the pieces that leave walkable ground on the fine mask.
function P.Points(step, build)
    local points = cache[step]
    if points and points.coarse and build ~= false then
        if P.FINE > 0 then points = Refine(points) else points.coarse = nil end
        cache[step] = points
    elseif points == nil and step.path and step.path[2] and step.path[1].wx and build ~= false then
        points = Build(step)
        cache[step] = points
    elseif points == nil and not (step.path and step.path[2] and step.path[1].wx) then
        points = false
    end
    return points
end

function P.Nodes(step)
    local out = {}
    for _, p in ipairs(step.path or {}) do
        out[#out + 1] = p.wx
        out[#out + 1] = p.wy
    end
    return out
end
