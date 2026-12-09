return function(G, H)
    local Slotted, Name, Part, N, Resolve, EPS, Boxes = H.Slotted, H.Name, H.Part, H.N, H.Resolve, H.EPS, H.Boxes

    local function Header(c)
        return c.zoneHeader or (c.SetLocked and c.fold) and true or false
    end

    local function Children(p, page, memo)
        local list, lost = {}, {}
        local body = p:Body()
        local bx, top = Resolve(body, page, memo, {})
        if not bx or type(top) ~= "number" then return list, nil, tostring(top) end
        for _, c in ipairs(body.children) do
            local blank = c.kind == "FontString" and (c.text or "") == ""
            if c.shown ~= false and c.kind ~= "Texture" and not blank then
                local x, y, w, h = Resolve(c, page, memo, {})
                if x then
                    list[#list + 1] = { c = c, x = x, y = y - top, w = w, h = h, col = x - (c.stackX or 0), label = Part(c) }
                else
                    lost[#lost + 1] = Part(c)
                end
            end
        end
        return list, bx, nil, lost
    end

    local function Origins(p, UI, bx)
        if not p.rows or #p.rows == 0 then return nil end
        local GR = UI.Grid
        local n = p.columns or 1
        local colW = math.floor((p:BodyWidth() - (n - 1) * GR.GUTTER) / n)
        local list = {}
        for c = 1, n do list[c] = bx + (p.area and 0 or GR.INSET) + (c - 1) * (colW + GR.GUTTER) end
        return list
    end

    local function Away(col, origins)
        local best
        for _, o in ipairs(origins) do
            local d = math.abs(col - o)
            if not best or d < best then best = d end
        end
        return best
    end

    local function Overlap(a, b)
        return a.x < b.x + b.w - EPS and b.x < a.x + a.w - EPS
    end

    local function Predecessor(list, it)
        local best
        for _, o in ipairs(list) do
            if o ~= it and o.y + o.h <= it.y + EPS and Overlap(o, it) and (not best or o.y + o.h > best.y + best.h) then
                best = o
            end
        end
        return best
    end

    function G.PanelRhythm(p, page, UI, allow)
        local L, out, examined = UI.Layout, {}, 0
        if not p.Body or p.body.shown == false then return out, examined, 0, false end
        local name = Name(p)
        local list, bx, why, lost = Children(p, page, {})
        if not bx then
            out[1] = name .. ": body unresolved: " .. why
            return out, examined, 0, false
        end
        for _, label in ipairs(lost) do out[#out + 1] = name .. ": unresolved child " .. label end
        table.sort(list, function(a, b)
            if a.y ~= b.y then return a.y < b.y end
            return a.x < b.x
        end)
        local origins = Origins(p, UI, bx)
        for _, it in ipairs(list) do
            local prev = Predecessor(list, it)
            local off
            if origins then
                off = Away(it.col, origins)
            elseif prev then
                off = math.abs(it.col - prev.col)
            end
            if prev then
                examined = examined + 1
                local want = prev.y + prev.h + (Header(it.c) and L.GROUP_GAP or L.ROW_GAP)
                local allowed = allow and allow.Match(name .. ": " .. it.label .. " after " .. prev.label)
                if math.abs(it.y - want) > EPS and not allowed then
                    out[#out + 1] = name .. ": " .. it.label .. " at " .. N(it.y) .. ", want " .. N(want)
                end
            elseif math.abs(it.y) > EPS and not (allow and allow.Match(name .. ": " .. it.label .. " at top")) then
                out[#out + 1] = name .. ": " .. it.label .. " first at " .. N(it.y) .. ", want 0"
            end
            if off and off > EPS then out[#out + 1] = name .. ": " .. it.label .. " off its column by " .. N(off) end
        end
        for i = 1, #list do
            for j = i + 1, #list do
                local a, b = list[i], list[j]
                if Boxes({ a.x, a.y, a.w, a.h }, { b.x, b.y, b.w, b.h }) then
                    out[#out + 1] = name .. ": " .. a.label .. " overlaps " .. b.label
                end
            end
        end
        return out, examined, #list, true
    end

    function G.Rhythm(page, UI, allow)
        local out, examined, stats = {}, 0, {}
        for _, p in ipairs(Slotted(page)) do
            local found, n, count, shown = G.PanelRhythm(p, page, UI, allow)
            for _, finding in ipairs(found) do out[#out + 1] = finding end
            examined = examined + n
            stats[#stats + 1] = { name = Name(p), examined = n, count = count, shown = shown }
        end
        return out, examined, stats
    end
end
