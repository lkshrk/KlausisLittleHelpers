local _, ns = ...

local RG = {}
ns.RouteTerrainGrid = RG

RG.SWIM_EXTRA = 0.48
RG.MAX_LINES = 20000

local byte, char, rep, floor, sqrt = string.byte, string.char, string.rep, math.floor, math.sqrt
local decoded = setmetatable({}, { __mode = "k" })

local function Rows(c)
    local rows = decoded[c]
    if not rows then
        rows = { region = {}, wet = {}, road = {}, share = {}, shares = 0 }
        decoded[c] = rows
    end
    return rows
end

local function Regions(c, rows, row)
    local line = rows.region[row]
    if not line then
        local runs, parts = c.grid[row + 1], {}
        for i = 1, #runs, 2 do parts[#parts + 1] = rep(char(runs[i]), runs[i + 1]) end
        line = table.concat(parts)
        rows.region[row] = line
    end
    return line
end

local function Marks(source, kept, row)
    local line = kept[row]
    if not line then
        local runs, parts = source and source[row + 1] or {}, {}
        for i = 1, #runs do parts[i] = rep(i % 2 == 1 and "\0" or "\1", runs[i]) end
        line = table.concat(parts)
        kept[row] = line
    end
    return line
end

local function Water(c, rows, row)
    return Marks(c.wet, rows.wet, row)
end

function RG.At(c, row, col)
    if row < 0 or row >= c.rows or col < 0 or col >= c.cols then return 0 end
    return byte(Regions(c, Rows(c), row), col + 1) or 0
end

function RG.Wet(c, row, col)
    if row < 0 or row >= c.rows or col < 0 or col >= c.cols then return false end
    return byte(Water(c, Rows(c), row), col + 1) == 1
end

function RG.Road(c, row, col)
    if not c.road or row < 0 or row >= c.rows or col < 0 or col >= c.cols then return false end
    return byte(Marks(c.road, Rows(c).road, row), col + 1) == 1
end

function RG.Roads(c, r0, c0, r1, c1)
    if not c.road then return false end
    for row = math.max(r0, 0), math.min(r1, c.rows - 1) do
        local runs, at = c.road[row + 1], 0
        for i = 1, #runs do
            local stop = at + runs[i]
            if i % 2 == 0 and at <= c1 and stop > c0 then return true end
            at = stop
        end
    end
    return false
end

function RG.Cell(c, x, y)
    return floor((c.top - y) / c.cell), floor((c.left - x) / c.cell)
end

-- Deep water has no region but is swum, so wet cells off the region count too.
local function Share(c, rows, region, ar, ac, br, bc)
    local n = math.max(math.abs(br - ar), math.abs(bc - ac)) + 1
    local wet, last, regions, water = 0, nil, nil, nil
    for k = 0, n do
        local t = k / n
        local row, col = floor(ar + (br - ar) * t + 0.5), floor(ac + (bc - ac) * t + 0.5)
        if row >= 0 and row < c.rows and col >= 0 and col < c.cols then
            if row ~= last then last, regions, water = row, Regions(c, rows, row), Water(c, rows, row) end
            if byte(water, col + 1) == 1 then
                local id = byte(regions, col + 1)
                if id == region or id == 0 then wet = wet + 1 end
            end
        end
    end
    return wet / (n + 1)
end

function RG.Line(c, region, ax, ay, bx, by)
    local rows = Rows(c)
    local dx, dy = bx - ax, by - ay
    local yards = sqrt(dx * dx + dy * dy)
    local ar, ac = RG.Cell(c, ax, ay)
    local br, bc = RG.Cell(c, bx, by)
    local from, to = ar * c.cols + ac, br * c.cols + bc
    if from > to then from, to, ar, ac, br, bc = to, from, br, bc, ar, ac end
    local key = (from * c.rows * c.cols + to) * 256 + region
    local share = rows.share[key]
    if not share then
        if rows.shares >= RG.MAX_LINES then rows.share, rows.shares = {}, 0 end
        share = Share(c, rows, region, ar, ac, br, bc)
        rows.share[key], rows.shares = share, rows.shares + 1
    end
    return share * yards, yards
end
