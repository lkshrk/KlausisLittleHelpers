local _, ns = ...

ns.RouteGraph = ns.RouteGraph or {}
local G = ns.RouteGraph

local function HeapLess(hd, hv, a, b)
    return hd[a] < hd[b] or (hd[a] == hd[b] and hv[a] < hv[b])
end

local function HeapPush(hd, hv, size, d, v)
    size = size + 1
    local c = size
    hd[c], hv[c] = d, v
    while c > 1 do
        local p = math.floor(c / 2)
        if not HeapLess(hd, hv, c, p) then break end
        hd[c], hd[p], hv[c], hv[p] = hd[p], hd[c], hv[p], hv[c]
        c = p
    end
    return size
end

local function HeapPop(hd, hv, size)
    local d, v = hd[1], hv[1]
    hd[1], hv[1] = hd[size], hv[size]
    hd[size], hv[size] = nil, nil
    size = size - 1
    local p = 1
    while true do
        local l, small = p * 2, p
        if l <= size and HeapLess(hd, hv, l, small) then small = l end
        if l + 1 <= size and HeapLess(hd, hv, l + 1, small) then small = l + 1 end
        if small == p then break end
        hd[p], hd[small], hv[p], hv[small] = hd[small], hd[p], hv[small], hv[p]
        p = small
    end
    return d, v, size
end

-- A ground edge with `hold` ends a walk: a free vertex is never a pass-through hub between two ground edges.
function G.Dijkstra(vertices, edges, source, hd, hv)
    local n = #vertices
    local dist, prev, via, last = {}, {}, {}, {}
    for s = 1, 2 * n do dist[s] = math.huge end
    dist[source] = 0
    local size = 0
    hd, hv = hd or {}, hv or {}
    if dist[source] < math.huge then size = HeapPush(hd, hv, size, 0, source) end
    while size > 0 do
        ns.Async.Yield()
        local best, s
        best, s, size = HeapPop(hd, hv, size)
        if best == dist[s] then
            local held = s > n
            for _, edge in ipairs(edges[held and s - n or s]) do
                if not (held and edge.step == "ground") then
                    local t, to = best + edge.time, edge.hold and edge.to + n or edge.to
                    if t < dist[to] then
                        dist[to], prev[to], via[to] = t, s, edge.step
                        size = HeapPush(hd, hv, size, t, to)
                    end
                end
            end
        end
    end
    local out = {}
    for v = 1, n do
        out[v], last[v] = dist[v], v
        if dist[v + n] < dist[v] then out[v], last[v] = dist[v + n], v + n end
    end
    prev.last = last
    return out, prev, via
end

function G.KeyCosts(vertices, edges, keys)
    local cost, searches, hd, hv = {}, {}, {}, {}
    for a = 1, keys do
        local dist, prev, via = G.Dijkstra(vertices, edges, a, hd, hv)
        cost[a] = {}
        for b = 1, keys do cost[a][b] = dist[b] end
        searches[a] = { prev = prev, via = via, dist = cost[a] }
    end
    return cost, searches
end

local function Point(v, link)
    return { wx = v.wx, wy = v.wy, zones = v.zones, ground = v.regions and true or nil, link = link or nil }
end

function G.Steps(vertices, prev, via, source, target)
    local n = #vertices
    local function At(s) return vertices[s > n and s - n or s] end
    local chain = {}
    local s = prev.last and prev.last[target] or target
    while s ~= source do
        table.insert(chain, 1, { from = At(prev[s]), to = At(s), step = via[s] })
        s = prev[s]
    end
    local steps = {}
    for _, link in ipairs(chain) do
        local kind = type(link.step) == "table" and link.step.kind or link.step
        local last = steps[#steps]
        if kind == "ground" and last and last.kind == "ground" then
            last.to = link.to
        else
            last = { kind = kind, from = link.from, to = link.to, hops = type(link.step) == "table" and link.step.hops or nil, spellID = kind == "teleport" and link.to.spellID or nil }
            steps[#steps + 1] = last
            if kind == "ground" then last.path = { Point(link.from) } end
        end
        if kind == "ground" then last.path[#last.path + 1] = Point(link.to, link.from.other == link.to) end
    end
    return steps
end
