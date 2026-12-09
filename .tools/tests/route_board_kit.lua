local function Plain(text) return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function Kit(fx)
    local UI = fx.ns.UI
    local k = { UI = UI, SEP = UI.Style.SEP, page = fx.page }
    function k.Summary() return Plain(fx.page.band.summary:GetText()) end
    function k.Colour(fs, name)
        local r, g, b = UI.Style.Color(name)
        local c = fs.textColor
        return c ~= nil and math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6
    end
    function k.Hover(f) fx.env.Fire(f, "OnEnter") end
    function k.Leave(f) fx.env.Fire(f, "OnLeave") end
    function k.Tip() return fx.env.tooltip.lines or {} end
    function k.TipTitle() local l = k.Tip()[1]; return l and l.left end
    function k.TipLine(i) local l = k.Tip()[i + 1]; return l and l.left end
    function k.TipGrey(i)
        local r, g, b = UI.Style.Color("grey")
        local n = 0
        for _, l in ipairs(k.Tip()) do
            if l.r == r and l.g == g and l.b == b then
                n = n + 1
                if n == i then return l.left end
            end
        end
    end
    function k.Row(i) return fx.page.stopRows[i] end
    return k
end

local function Calls(fx)
    local out = { count = {}, preview = {} }
    for kind in pairs(out) do for key, n in pairs(fx.calls[kind]) do out[kind][key] = n end end
    return out
end

local function Diff(a, b)
    local out = { count = {}, preview = {} }
    for kind in pairs(out) do
        for key, n in pairs(b[kind]) do
            local d = n - (a[kind][key] or 0)
            if d ~= 0 then out[kind][key] = d end
        end
    end
    return out
end

return { Plain = Plain, Kit = Kit, Calls = Calls, Diff = Diff }
