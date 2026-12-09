local FX = { TOPLEFT = 0, LEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, TOPRIGHT = 1, RIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { TOPLEFT = 0, TOP = 0, TOPRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, BOTTOMLEFT = 1, BOTTOM = 1, BOTTOMRIGHT = 1 }

local R = {}

local function Size(o)
    local w, h = o.width, o.height
    if o.kind == "FontString" then
        if not w or w <= 0 then w = o:GetStringWidth() end
        h = o:GetStringHeight()
    end
    return w, h
end

local function Axis(cons, size, what)
    local a, b
    for _, c in ipairs(cons) do
        if not a then a = c elseif c[1] ~= a[1] then b = c break end
    end
    if not a then return nil, "no " .. what .. " anchor" end
    if b then
        local span = (b[2] - a[2]) / (b[1] - a[1])
        return a[2] - a[1] * span, span
    end
    if not size then return nil, "one " .. what .. " anchor and no size" end
    return a[2] - a[1] * size, size
end

local function Scaled(o, page)
    local p = o
    while p and p ~= page do
        if p.scale and p.scale ~= 1 then return true end
        p = p.parent
    end
    return false
end

local function Resolve(o, page, memo, visiting)
    if o == page then return 0, 0, page:GetWidth(), page:GetHeight() end
    local hit = memo[o]
    if hit then return unpack(hit, 1, 4) end
    if visiting[o] then return nil, "anchor cycle" end
    if Scaled(o, page) then return nil, "scaled" end
    visiting[o] = true
    local hs, vs, why = {}, {}, nil
    for i = 1, #o.points do
        local point, rel, relPoint, dx, dy = o:GetPoint(i)
        if type(rel) ~= "table" or not rel.points then
            why = "anchor to " .. tostring(rel)
            break
        end
        local rx, ry, rw, rh = Resolve(rel, page, memo, visiting)
        if not rx then
            why = ry
            break
        end
        hs[#hs + 1] = { FX[point], rx + FX[relPoint] * rw + dx }
        vs[#vs + 1] = { FY[point], ry + FY[relPoint] * rh - dy }
    end
    local out
    if not why then
        local w, h = Size(o)
        local x, ww = Axis(hs, w, "horizontal")
        local y, hh
        if x then y, hh = Axis(vs, h, "vertical") end
        if x and y then
            local blank = o.kind == "FontString" and (o.text or "") == ""
            if (ww <= 0 or hh <= 0) and not blank then why = "size " .. ww .. "x" .. hh else out = { x, y, ww, hh } end
        else
            why = x and hh or ww
        end
    end
    visiting[o] = nil
    if out then
        memo[o] = out
        return unpack(out, 1, 4)
    end
    return nil, why
end

R.Resolve = Resolve

function R.Rect(o, page)
    return Resolve(o, page, {}, {})
end

return R
