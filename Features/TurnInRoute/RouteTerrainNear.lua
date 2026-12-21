local _, ns = ...

local RN = {}
ns.RouteTerrainNear = RN

local RG = ns.RouteTerrainGrid

RN.RANGE = 500
RN.LIMIT = 2000
RN.BUDGET = 6000
RN.REACH = 4
RN.MAX_ROWS = 600
RN.MAX_PAIRS = 2000
RN.SWIM = 1 + RG.SWIM_EXTRA

local byte, floor, abs, max = string.byte, math.floor, math.abs, math.max
local DIAGONAL, WIDE, LONG, FULL = 1.41421356, 100000, 89, 65535
local power = {}
for bit = 0, 15 do power[bit] = 2 ^ bit end
local kept = setmetatable({}, { __mode = "k" })
local MAIN = {}
-- Per coroutine, so a plan run between the slices of a paused job keeps its own budget.
local spentBy = setmetatable({}, { __mode = "k" })

local function Thread() return coroutine.running() or MAIN end

function RN.Begin() spentBy[Thread()] = 0 end

local function Digit(text, pos)
    local b = byte(text, pos)
    return b > 91 and b - 37 or b - 35
end

local function Masks(bits, k)
    local at = floor(k / 2) * 5
    if at + 5 > #bits then
        return Digit(bits, at + 1) * 8100 + Digit(bits, at + 2) * 90 + Digit(bits, at + 3)
    end
    local v = 0
    for i = 1, 5 do v = v * 90 + Digit(bits, at + i) end
    if k % 2 == 0 then return v % 65536 end
    return floor(v / 65536)
end

local function Cache(c)
    local cache = kept[c]
    if not cache or cache.count > RN.MAX_ROWS or cache.pairs > RN.MAX_PAIRS then
        cache = { rows = {}, count = 0, found = {}, pairs = 0 }
        kept[c] = cache
    end
    return cache
end

local function Row(c, cache, row)
    local line = cache.rows[row]
    if line then return line end
    line = {}
    local runs, bits = c.fine.runs[row + 1], c.fine.bits[row + 1]
    local col, k, pos, unlike = 0, 0, 1, false
    while runs and pos <= #runs do
        local n = Digit(runs, pos)
        pos = pos + 1
        if n == LONG then
            n = Digit(runs, pos) * 90 + Digit(runs, pos + 1)
            pos = pos + 2
        end
        if unlike then
            for i = 0, n - 1 do line[col + i] = Masks(bits, k + i) end
            k = k + n
        end
        col, unlike = col + n, not unlike
    end
    cache.rows[row], cache.count = line, cache.count + 1
    return line
end

local function Open(c, cache, per, row, col)
    if row < 0 or col < 0 then return false end
    local cr, cc = floor(row / per), floor(col / per)
    if cr >= c.rows or cc >= c.cols then return false end
    local line = cache.rows[cr] or Row(c, cache, cr)
    local mask = line[cc]
    if not mask then
        mask = RG.At(c, cr, cc) ~= 0 and FULL or 0
        line[cc] = mask
    end
    if mask == FULL then return true end
    if mask == 0 then return false end
    return floor(mask / power[(row - cr * per) * per + col - cc * per]) % 2 == 1
end

local function Snap(c, cache, per, row, col)
    if Open(c, cache, per, row, col) then return row, col end
    local best, br, bc
    for dr = -RN.REACH, RN.REACH do
        for dc = -RN.REACH, RN.REACH do
            local d = dr * dr + dc * dc
            if (not best or d < best) and Open(c, cache, per, row + dr, col + dc) then best, br, bc = d, row + dr, col + dc end
        end
    end
    return br, bc
end

local function Sight(c, cache, per, ar, ac, br, bc)
    local n = max(abs(br - ar), abs(bc - ac))
    local pr, pc = ar, ac
    for k = 1, n do
        local row, col = floor(ar + (br - ar) * k / n + 0.5), floor(ac + (bc - ac) * k / n + 0.5)
        if not Open(c, cache, per, row, col) then return false end
        if row ~= pr and col ~= pc and not (Open(c, cache, per, row, pc) and Open(c, cache, per, pr, col)) then return false end
        pr, pc = row, col
    end
    return true
end

local function Push(hd, hv, n, d, v)
    n = n + 1
    local i = n
    while i > 1 do
        local p = floor(i / 2)
        if hd[p] <= d then break end
        hd[i], hv[i] = hd[p], hv[p]
        i = p
    end
    hd[i], hv[i] = d, v
    return n
end

local function Pop(hd, hv, n)
    local v, ld, lv = hv[1], hd[n], hv[n]
    hd[n], hv[n] = nil, nil
    n = n - 1
    if n > 0 then
        local i = 1
        while true do
            local l = i * 2
            if l > n then break end
            if l < n and hd[l + 1] < hd[l] then l = l + 1 end
            if hd[l] >= ld then break end
            hd[i], hv[i] = hd[l], hv[l]
            i = l
        end
        hd[i], hv[i] = ld, lv
    end
    return v, n
end

local function Pace(c, per, row, col)
    return RG.Wet(c, floor(row / per), floor(col / per)) and RN.SWIM or 1
end

local function Search(c, cache, per, region, ar, ac, br, bc, limit)
    local start, goal = ar * WIDE + ac, br * WIDE + bc
    local cost, closed, hd, hv, n, done = { [start] = 0 }, {}, {}, {}, 0, 0
    n = Push(hd, hv, n, 0, start)
    local Yield = ns.Async.Yield
    while n > 0 do
        Yield()
        local v
        v, n = Pop(hd, hv, n)
        if not closed[v] then
            if v == goal then return cost[v], done end
            closed[v], done = true, done + 1
            if done > limit then return nil, done end
            local row = floor(v / WIDE)
            local col = v - row * WIDE
            local here, pace = cost[v], Pace(c, per, row, col)
            for dr = -1, 1 do
                for dc = -1, 1 do
                    local rr, cc = row + dr, col + dc
                    local w = rr * WIDE + cc
                    if w ~= v and not closed[w] and Open(c, cache, per, rr, cc)
                        and (dr == 0 or dc == 0 or (Open(c, cache, per, row, cc) and Open(c, cache, per, rr, col))) then
                        local id = RG.At(c, floor(rr / per), floor(cc / per))
                        if id == region or id == 0 then
                            local t = here + ((dr ~= 0 and dc ~= 0) and DIAGONAL or 1) * (pace + Pace(c, per, rr, cc)) / 2
                            if not cost[w] or t < cost[w] then
                                cost[w] = t
                                local hr, hc = abs(rr - br), abs(cc - bc)
                                n = Push(hd, hv, n, t + (hr > hc and hr + (DIAGONAL - 1) * hc or hc + (DIAGONAL - 1) * hr), w)
                            end
                        end
                    end
                end
            end
        end
    end
    return nil, done
end

function RN.Open(c, row, col)
    return c.fine ~= nil and Open(c, Cache(c), c.fine.per, row, col)
end

-- Yards between two points of one region, false with nothing in the way, nil when unknown or RN.BUDGET is spent.
function RN.Yards(c, region, ax, ay, bx, by)
    local fine = c.fine
    if not fine then return nil end
    local cache, per, size = Cache(c), fine.per, c.cell / fine.per
    local ar, ac = Snap(c, cache, per, floor((c.top - ay) / size), floor((c.left - ax) / size))
    local br, bc = Snap(c, cache, per, floor((c.top - by) / size), floor((c.left - bx) / size))
    if not (ar and br) then return nil end
    if ar * WIDE + ac > br * WIDE + bc then ar, ac, br, bc = br, bc, ar, ac end
    local from = cache.found[ar * WIDE + ac]
    if not from then
        from = {}
        cache.found[ar * WIDE + ac] = from
    end
    local key = (br * WIDE + bc) * 256 + region
    local yards = from[key]
    local thread = Thread()
    local spent = spentBy[thread] or 0
    if yards == nil then
        if Sight(c, cache, per, ar, ac, br, bc) then
            yards = false
        elseif spent >= RN.BUDGET then
            return nil
        else
            local cells, done = Search(c, cache, per, region, ar, ac, br, bc, math.min(RN.LIMIT, RN.BUDGET - spent))
            spent = spent + done
            spentBy[thread] = spent
            if not cells and spent >= RN.BUDGET then return nil end
            yards = cells and cells * size or 0
        end
        from[key], cache.pairs = yards, cache.pairs + 1
    end
    if yards == 0 then return nil end
    return yards
end
