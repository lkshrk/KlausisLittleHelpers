local _, ns = ...
local UI = ns.UI

local DEFAULT_HEIGHT = 4

local function PaintFill(bar)
    if bar.color then
        bar.fill:SetColorTexture(bar.color[1], bar.color[2], bar.color[3], 1)
    else
        bar.fill:SetColorTexture(UI.Accent())
    end
end

function UI.ProgressBar(parent, opts)
    opts = opts or {}
    local bar = CreateFrame("Frame", nil, parent)
    bar.barWidth, bar.height = opts.width or 0, opts.height or DEFAULT_HEIGHT
    bar.color = opts.color
    bar:SetSize(bar.barWidth, bar.height)
    local t = opts.track or UI.Palette.line
    bar.track = UI.Solid(bar, "BACKGROUND", t[1], t[2], t[3], t[4])
    bar.track:SetAllPoints()
    bar.fill = UI.Solid(bar, "ARTWORK", 1, 1, 1, 1)
    bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    bar.fill:SetWidth(0)
    bar.fill:Hide()

    function bar:SetValue(cur, max)
        local frac = 0
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            frac = math.max(0, math.min(1, cur / max))
        end
        self.frac = frac
        local w = self.barWidth * frac
        PaintFill(self)
        self.fill:SetWidth(w)
        self.fill:SetShown(w > 0)
    end
    function bar:SetColor(r, g, b)
        self.color = { r, g, b }
        PaintFill(self)
    end
    function bar:SetBarWidth(w)
        self.barWidth = w
        self:SetWidth(w)
        self:SetValue(self.frac, 1)
    end
    bar.OnLooksChanged = PaintFill
    UI.OnLooksChanged(bar)
    return bar
end
