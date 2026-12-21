local K = setfenv(loadfile(".tools/tests/routeterrain_kit.lua"), getfenv(1))()
local KALIMDOR, EASTERN = 1414, 1415
addon("Features/TurnInRoute/RoutePath.lua")
addon("Features/TurnInRoute/RoutePathCity.lua")

K.taxi, K.known = {}, {}
for cont, c in pairs({ [KALIMDOR] = ns.Terrain[KALIMDOR], [EASTERN] = ns.Terrain[EASTERN] }) do
    for _, f in ipairs(c.fixed) do
        if f[3] ~= 0 then K.taxi[f[3]] = { name = "n" .. f[3], faction = 2, wx = f[1], wy = f[2], continent = cont }; K.known[f[3]] = true end
    end
end

local function Stops(n, cont, seed)
    local list, ids = {}, {}
    for id, z in pairs(K.gateData.zones) do if z.continent == cont then ids[#ids + 1] = id end end
    table.sort(ids)
    math.randomseed(seed)
    for i = 1, n do
        local s = K.Stop(ids[(i - 1) % #ids + 1], 0.3 + math.random() * 0.4, 0.3 + math.random() * 0.4)
        s.questIds = { i }
        list[#list + 1] = s
    end
    return list
end

local function Hash(text)
    local h = 0
    for i = 1, #text do h = (h * 31 + text:byte(i)) % 2147483647 end
    return h
end

local function Num(v) return ("%.2f"):format(v or 0) end

local function Signature(plan, paths)
    local order, parts = {}, {}
    for _, leg in ipairs(plan.route) do
        order[#order + 1] = leg.stop.questIds[1]
        parts[#parts + 1] = "t" .. Num(leg.time)
        for _, step in ipairs(leg.steps) do
            local sum = 0
            for _, p in ipairs(step.path or {}) do sum = sum + p.wx + p.wy end
            parts[#parts + 1] = step.kind .. ":" .. #(step.path or {}) .. ":" .. Num(sum)
            if paths and step.kind == "ground" then
                local points
                repeat points = ns.RoutePath.Points(step, true) until not (points and points.coarse)
                local psum = 0
                for _, v in ipairs(points or {}) do psum = psum + v end
                parts[#parts + 1] = "p" .. tostring(points and #points) .. ":" .. Num(psum)
            end
        end
    end
    return table.concat(order, ","), Hash(table.concat(parts, "|")), #plan.route
end

local CASES = {
    { "kalimdor-5", function() return Stops(5, KALIMDOR, 3) end, true },
    { "kalimdor-11", function() return Stops(11, KALIMDOR, 11) end },
    { "kalimdor-25", function() return Stops(25, KALIMDOR, 7) end },
    { "two-25", function()
        local m = Stops(13, KALIMDOR, 7)
        for _, s in ipairs(Stops(12, EASTERN, 7)) do m[#m + 1] = s end
        return m
    end },
}

function K.Pins()
    K.Start(KALIMDOR, 1446, -7223, -3736)
    local out = {}
    for _, case in ipairs(CASES) do
        local plan = ns.RouteTravel.Plan(case[2](), {})
        local order, hash, n = Signature(plan, case[3])
        out[#out + 1] = { name = case[1], order = order, hash = hash, legs = n }
    end
    return out
end

return K
