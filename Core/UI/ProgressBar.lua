local _, ns = ...
local UI = ns.UI

local DEFAULT_HEIGHT = 4

local function PaintFill(bar)
    local r, g, b
    if bar.color then
        r, g, b = bar.color[1], bar.color[2], bar.color[3]
    else
        r, g, b = UI.Accent()
    end
    bar.fill:SetColorTexture(r, g, b, 1)
    bar.projected:SetColorTexture(r, g, b, UI.IDLE_ALPHA)
end

local function Fraction(value, max)
    if type(value) ~= "number" or type(max) ~= "number" or max <= 0 then return 0 end
    return math.max(0, math.min(1, value / max))
end

local function Layout(bar)
    local w = bar.barWidth * bar.frac
    bar.fill:SetWidth(w)
    bar.fill:SetShown(w > 0)
    local extra = bar.barWidth * (Fraction(bar.projectedValue, bar.max) - bar.frac)
    bar.projected:ClearAllPoints()
    bar.projected:SetPoint("TOPLEFT", bar, "TOPLEFT", w, 0)
    bar.projected:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", w, 0)
    bar.projected:SetWidth(math.max(0, extra))
    bar.projected:SetShown(extra > 0)
end

local function PlaceTicks(bar)
    for i, t in ipairs(bar.ticks or {}) do
        local f = bar.tickFractions[i]
        t:ClearAllPoints()
        if f then
            t:SetPoint("TOPLEFT", bar, "TOPLEFT", math.max(0, math.min(math.floor(f * bar.barWidth), bar.barWidth - 1)), 0)
            t:Show()
        else
            t:Hide()
        end
    end
end

function UI.ProgressBar(parent, opts)
    opts = opts or {}
    local bar = CreateFrame("Frame", nil, parent)
    bar.barWidth, bar.height = opts.width or 0, opts.height or DEFAULT_HEIGHT
    bar.color, bar.frac = opts.color, 0
    bar:SetSize(bar.barWidth, bar.height)
    local t = opts.track or UI.Palette.line
    bar.track = UI.Solid(bar, "BACKGROUND", t[1], t[2], t[3], t[4])
    bar.track:SetAllPoints()
    bar.fill = UI.Solid(bar, "ARTWORK", 1, 1, 1, 1)
    bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.fill:SetWidth(0)
    bar.fill:Hide()
    bar.projected = UI.Solid(bar, "ARTWORK", 1, 1, 1, 1)
    bar.projected:Hide()

    function bar:SetValue(cur, max)
        self.frac, self.max = Fraction(cur, max), max
        PaintFill(self)
        Layout(self)
    end
    function bar:SetProjected(value)
        self.projectedValue = value
        Layout(self)
    end
    function bar:SetColor(r, g, b)
        self.color = { r, g, b }
        PaintFill(self)
    end
    function bar:SetBarWidth(w)
        self.barWidth = w
        self:SetWidth(w)
        Layout(self)
        PlaceTicks(self)
    end
    function bar:SetTicks(fractions)
        local kept = {}
        for _, f in ipairs(fractions or {}) do
            if type(f) == "number" and f >= 0 and f <= 1 then kept[#kept + 1] = f end
        end
        self.ticks = self.ticks or {}
        self.tickFractions = {}
        local c = UI.Palette.text2
        for i, f in ipairs(kept) do
            if not self.ticks[i] then
                local tick = UI.Solid(self, "OVERLAY", c[1], c[2], c[3], 1)
                tick:SetSize(1, self.height)
                self.ticks[i] = tick
            end
            self.tickFractions[i] = f
        end
        PlaceTicks(self)
    end
    bar.OnLooksChanged = PaintFill
    UI.OnLooksChanged(bar)
    return bar
end
