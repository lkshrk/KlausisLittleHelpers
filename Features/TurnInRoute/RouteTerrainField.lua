local _, ns = ...

local RF = {}
ns.RouteTerrainField = RF

RF.SPREAD = 2
RF.REACH = 2

local byte, floor, abs = string.byte, math.floor, math.abs
local shapes = setmetatable({}, { __mode = "k" })

local function Shape(entry)
    local shape = shapes[entry]
    if not shape then
        shape = { first = {}, pos = {} }
        local n = 0
        for row, spans in ipairs(entry[4]) do
            shape.first[row] = n
            for k = 2, #spans, 2 do n = n + spans[k] end
        end
        for i, ref in ipairs(entry[3]) do shape.pos[ref] = i end
        shapes[entry] = shape
    end
    return shape
end

local function Slot(entry, shape, row, col)
    local spans = entry[4][row + 1]
    if not spans then return nil end
    local n = shape.first[row + 1]
    for k = 1, #spans, 2 do
        local first, len = spans[k], spans[k + 1]
        if col < first then return nil end
        if col < first + len then return n + col - first end
        n = n + len
    end
end

local function Value(text, slot, unit)
    local a, b = byte(text, slot * 2 + 1, slot * 2 + 2)
    return ((a > 91 and a - 37 or a - 35) * 90 + (b > 91 and b - 37 or b - 35)) * unit
end

local function Nearest(entry, shape, row, col)
    local best, found
    for dr = -RF.REACH, RF.REACH do
        for dc = -RF.REACH, RF.REACH do
            local slot, d = Slot(entry, shape, row + dr, col + dc), dr * dr + dc * dc
            if slot and (not best or d < best) then best, found = d, slot end
        end
    end
    return found
end

function RF.Size(c)
    return c.field and c.cell * c.field.block
end

function RF.Index(c, region, ref)
    local entry = c.field and c.field[region]
    return entry and Shape(entry).pos[ref]
end

-- A neighbouring block whose walk differs by more than SPREAD blocks lies behind a wall and is left out of the blend.
function RF.Reach(c, region, x, y)
    local entry = c.field and c.field[region]
    if not entry then return nil end
    local shape, size, unit = Shape(entry), RF.Size(c), c.field.unit
    local fr, fc = (c.top - y) / size - entry[1], (c.left - x) / size - entry[2]
    local own = Slot(entry, shape, floor(fr), floor(fc))
    local slots, weights = {}, {}
    if own then
        local r0, c0 = floor(fr - 0.5), floor(fc - 0.5)
        local tr, tc = fr - 0.5 - r0, fc - 0.5 - c0
        for dr = 0, 1 do
            for dc = 0, 1 do
                local slot = Slot(entry, shape, r0 + dr, c0 + dc)
                if slot then
                    slots[#slots + 1] = slot
                    weights[#weights + 1] = (dr == 0 and 1 - tr or tr) * (dc == 0 and 1 - tc or tc)
                end
            end
        end
    else
        own = Nearest(entry, shape, floor(fr), floor(fc))
        if not own then return nil end
    end
    local out, limit = {}, RF.SPREAD * size
    for i = 1, #entry[3] do
        local text = entry[4 + i]
        local base = Value(text, own, unit)
        local sum, total = 0, 0
        for k = 1, #slots do
            local v = Value(text, slots[k], unit)
            if abs(v - base) <= limit then sum, total = sum + v * weights[k], total + weights[k] end
        end
        out[i] = total > 0 and sum / total or base
    end
    return out
end

function RF.Apart(a, b)
    local most = 0
    for i = 1, #a do
        local d = abs(a[i] - b[i])
        if d > most then most = d end
    end
    return most
end
