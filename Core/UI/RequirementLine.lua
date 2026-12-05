local _, ns = ...
local UI = ns.UI

local HEIGHT = 18
local ICON_SIZE = 14
local GAP = 8

function UI.RequirementLine(parent, opts)
    opts = opts or {}
    local line = CreateFrame("Frame", nil, parent)
    line.width, line.height = opts.width or 0, HEIGHT
    line:SetSize(line.width, HEIGHT)
    line.status = line:CreateTexture(nil, "ARTWORK")
    line.status:SetSize(ICON_SIZE, ICON_SIZE)
    line.status:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.text = UI.Font(line, 14, 1, 1, 1)
    line.text:SetWordWrap(false)
    line.text:SetJustifyH("LEFT")
    line.text:SetPoint("LEFT", line.status, "RIGHT", GAP, 0)

    local function FitText(w)
        if w and w > 0 then line.text:SetWidth(math.max(1, w - ICON_SIZE - GAP)) end
    end
    FitText(line.width)
    line:SetScript("OnSizeChanged", function(_, w) line.width = w; FitText(w) end)

    function line:SetLineWidth(w)
        self:SetWidth(w)
        self.width = w
        FitText(w)
    end

    function line:Set(text, met)
        self.text:SetText(text)
        self.met = met
        UI.Textures.Apply(self.status, met and "met" or "unmet")
        self:SetHover(false)
    end

    function line:SetHover(on)
        self.hover = on and true or false
        if on then
            local r, g, b = UI.Accent()
            self.text:SetTextColor(r, g, b, 1)
        elseif self.met then
            self.text:SetTextColor(1, 1, 1, 1)
        else
            local red = UI.Palette.red
            self.text:SetTextColor(red[1], red[2], red[3], 1)
        end
    end

    function line:OnLooksChanged()
        if self.hover then self:SetHover(true) end
    end
    UI.OnLooksChanged(line)

    return line
end
