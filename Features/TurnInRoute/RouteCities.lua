local _, ns = ...

local RC = {}
ns.RouteCities = RC

local byte, floor = string.byte, math.floor

local function Line(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

function RC.City(va, vb)
    local cities = ns.Data and ns.Data.Cities
    if not (cities and va.zones and vb.zones) then return nil end
    for _, z in ipairs(va.zones) do
        local city = cities[z]
        if city and city.instance == va.instance and va.instance == vb.instance then
            for _, y in ipairs(vb.zones) do
                if y == z then return city end
            end
        end
    end
    return nil
end

function RC.Hub(city, wx, wy)
    local best, at = math.huge, nil
    for i, h in ipairs(city.hubs) do
        local d = Line(wx, wy, h.wx, h.wy)
        if d < best then best, at = d, i end
    end
    return at, best
end

function RC.Between(city, a, b)
    if a == b then return 0 end
    if a > b then a, b = b, a end
    return city.dist[(a - 1) * #city.hubs - a * (a - 1) / 2 + b - a]
end

local function Digit(c)
    return c > 91 and c - 37 or c - 35
end

-- Hub, yards to it and the links of one layer's cell: per direction (east, south-east, south, south-west) a base-3 digit, 0 a wall, else 1 + the layer walked to.
function RC.Cell(grid, row, col, layer)
    local set = grid
    if layer == 1 then set = grid.upper end
    local text = set and set.rows[row + 1]
    local slot = text and col - set.cols[row + 1]
    if not slot or slot < 0 then return nil end
    local a, b, links = byte(text, slot * 3 + 1, slot * 3 + 3)
    if not links or a == 35 then return nil end
    return Digit(a), Digit(b) * grid.unit, Digit(links)
end

function RC.Upper(grid, wx, wy)
    local upper, flip = grid.stand == 2, grid.flip
    for i = 1, flip and #flip or 0, 2 do
        if Line(wx, wy, flip[i], flip[i + 1]) <= grid.reach then return not upper end
    end
    return upper
end

-- The grid names the hub nearest by walking; the nearest by the line may stand behind a wall.
function RC.Spot(grid, wx, wy)
    local size, upper = grid.size, RC.Upper(grid, wx, wy)
    local col, row = floor((wx - grid.x) / size), floor((wy - grid.y) / size)
    for ring = 0, grid.rings do
        local best, yards, atRow, atCol, atLayer
        for r = row - ring, row + ring do
            for c = col - ring, col + ring do
                if math.max(math.abs(r - row), math.abs(c - col)) == ring then
                    local layer = upper and 1 or 0
                    local hub, walk = RC.Cell(grid, r, c, layer)
                    if not hub and upper then
                        layer = 0
                        hub, walk = RC.Cell(grid, r, c, 0)
                    end
                    if hub then
                        if ring > 0 then walk = walk + Line(wx, wy, grid.x + (c + 0.5) * size, grid.y + (r + 0.5) * size) end
                        if not yards or walk < yards then best, yards, atRow, atCol, atLayer = hub, walk, r, c, layer end
                    end
                end
            end
        end
        if best then return best, yards, atRow, atCol, atLayer end
    end
    return nil
end

function RC.Bind(city, wx, wy)
    if city.grid then
        local hub, yards = RC.Spot(city.grid, wx, wy)
        if hub then return hub, yards end
    end
    local hub, line = RC.Hub(city, wx, wy)
    return hub, line * city.inner
end

function RC.Yards(city, ax, ay, bx, by)
    local straight = Line(ax, ay, bx, by)
    local a, fromA = RC.Bind(city, ax, ay)
    local b, fromB = RC.Bind(city, bx, by)
    local walk = RC.Between(city, a, b)
    if not walk then return nil end
    local off = fromA + fromB
    return math.max(straight, math.min(walk + off, math.max(walk - off, straight * city.base)))
end

function RC.Walk(va, vb)
    local city = RC.City(va, vb)
    if not (city and va.wx and vb.wx) then return nil end
    return RC.Yards(city, va.wx, va.wy, vb.wx, vb.wy)
end
