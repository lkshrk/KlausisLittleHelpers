local _, ns = ...

local P = ns.RoutePath
local RC = ns.RouteCities

local floor, sqrt, huge = math.floor, math.sqrt, math.huge
local CITY_COLS = 1024

local POW = { [0] = { [1] = 1 }, [1] = { [1] = 3, [0] = 9, [-1] = 27 } }
local STEP = { [1] = 0, [3] = 1, [9] = 2, [27] = 3 }
local walls = setmetatable({}, { __mode = "k" })

local function Walls(grid)
    local set = walls[grid]
    if not set then
        set = { sheer = {}, across = {} }
        for _, id in ipairs(grid.sheer or {}) do set.sheer[id] = true end
        for _, id in ipairs(grid.across or {}) do set.across[id] = true end
        walls[grid] = set
    end
    return set
end

-- 0 = walked, 1 = a wall of about one height, nil = no step; the cell first in reading order holds the step.
local function Step(grid, set, row, col, layer, toRow, toCol, toLayer)
    if toRow < row or (toRow == row and toCol < col) then row, col, layer, toRow, toCol, toLayer = toRow, toCol, toLayer, row, col, layer end
    local pow = POW[toRow - row][toCol - col]
    local _, _, links = RC.Cell(grid, row, col, layer)
    if not (pow and links) then return nil end
    local state = floor(links / pow) % 3
    if state > 0 then return state == toLayer + 1 and 0 or nil end
    local id = ((row * CITY_COLS + col) * 2 + layer) * 4 + STEP[pow]
    if set.sheer[id] then return nil end
    local other = layer
    if set.across[id] then other = 1 - layer end
    return toLayer == other and 1 or nil
end

local function Lifts(grid)
    local LAYER, lifts = P.LAYER, {}
    for _, l in ipairs(grid.lifts or {}) do
        local a, b = (l[3] * LAYER + l[1]) * CITY_COLS + l[2], (l[6] * LAYER + l[4]) * CITY_COLS + l[5]
        lifts[a], lifts[b] = { b, l[7] / grid.size }, { a, l[7] / grid.size }
    end
    return lifts
end

-- A wall of about one height stays crossable at a price; floors join only where the grid links them or a lift runs, drawn as one piece.
-- Returns true for two points of one cell, false when the grid cannot draw them, else a job for P.CityRun.
function P.CityBegin(city, a, b)
    local grid, LAYER = city.grid, P.LAYER
    if not (grid and grid.upper) then return false end
    local _, _, ar, ac, al = RC.Spot(grid, a.wx, a.wy)
    local _, _, br, bc, bl = RC.Spot(grid, b.wx, b.wy)
    if not (ar and br) then return false end
    if ar == br and ac == bc and al == bl then return true end
    local lifts, set = Lifts(grid), Walls(grid)
    local function Move(row, col, toRow, toCol, length)
        local layer, toLayer = floor(row / LAYER), floor(toRow / LAYER)
        row, toRow = row % LAYER, toRow % LAYER
        local lift = lifts[(layer * LAYER + row) * CITY_COLS + col]
        if lift and lift[1] == (toLayer * LAYER + toRow) * CITY_COLS + toCol then return lift[2], 2 end
        if (row == toRow and col == toCol) or not RC.Cell(grid, toRow, toCol, toLayer) then return nil end
        local grade = Step(grid, set, row, col, layer, toRow, toCol, toLayer)
        if grade then return grade == 0 and length or length * P.WALL, grade end
        return nil
    end
    return { city = city, a = a, b = b, Move = Move, search = P.Begin(CITY_COLS, al * LAYER + ar, ac, bl * LAYER + br, bc, Move, 2) }
end

-- Settles at most `slice` cells: the x, y pairs between the two ends, false for no line or one far over the priced walk, nil when not done yet.
function P.CityRun(job, slice)
    local cells = P.Run(job.search, slice)
    if not cells then return cells end
    local city, a, b, LAYER = job.city, job.a, job.b, P.LAYER
    local grid = city.grid
    cells = P.Pull(CITY_COLS, cells, job.Move)
    local x, y, yards, points = a.wx, a.wy, 0, {}
    for i = 2, #cells do
        local px, py = b.wx, b.wy
        if i < #cells then px, py = grid.x + (cells[i] % CITY_COLS + 0.5) * grid.size, grid.y + (floor(cells[i] / CITY_COLS) % LAYER + 0.5) * grid.size end
        yards = yards + sqrt((px - x) ^ 2 + (py - y) ^ 2)
        x, y = px, py
        if i < #cells then points[#points + 1], points[#points + 2] = px, py end
    end
    if yards > RC.Yards(city, a.wx, a.wy, b.wx, b.wy) * P.OVER + 30 then return false end
    return points
end

function P.City(city, a, b, out)
    local job = P.CityBegin(city, a, b)
    if job == true or job == false then return job end
    local points = P.CityRun(job, huge)
    if not points then return false end
    for _, v in ipairs(points) do out[#out + 1] = v end
    return true
end
