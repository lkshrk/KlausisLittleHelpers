local _, ns = ...
local UI = ns.UI

local HEIGHT = 18
local ICON_SIZE = 14
local GAP = 8

function UI.RequirementLine(parent, opts)
    opts = opts or {}
    local iconSize, gap, wrap = opts.iconSize or ICON_SIZE, opts.gap or GAP, opts.wrap == true
    local line = CreateFrame("Frame", nil, parent)
    line.width, line.height, line.endRoom = opts.width or 0, HEIGHT, 0
    line:SetSize(line.width, HEIGHT)
    line.status = line:CreateTexture(nil, "ARTWORK")
    line.status:SetSize(iconSize, iconSize)
    line.text = UI.Style.Text(line, "body")
    line.text:SetWordWrap(wrap)
    line.text:SetJustifyH("LEFT")
    if wrap then
        line.status:SetPoint("CENTER", line, "TOPLEFT", iconSize / 2, -HEIGHT / 2)
    else
        line.status:SetPoint("CENTER", line, "LEFT", iconSize / 2, 0)
        line.text:SetPoint("LEFT", line, "LEFT", iconSize + gap, 0)
    end

    local function Fit()
        if not wrap then return end
        local _, size = line.text:GetFont()
        local pad = (HEIGHT - (size or 12)) / 2
        line.text:ClearAllPoints()
        line.text:SetPoint("TOPLEFT", line, "TOPLEFT", iconSize + gap, -pad)
        line.height = math.max(HEIGHT, line.text:GetStringHeight() + 2 * pad)
        line:SetHeight(line.height)
    end

    local function FitText(w)
        if w and w > 0 then line.text:SetWidth(math.max(1, w - iconSize - gap - line.endRoom)) end
        Fit()
    end
    FitText(line.width)
    line:SetScript("OnSizeChanged", function(_, w) line.width = w; FitText(w) end)

    function line:SetLineWidth(w)
        self:SetWidth(w)
        self.width = w
        FitText(w)
    end

    function line:SetEndRoom(px)
        self.endRoom = px or 0
        FitText(self.width)
    end

    function line:Set(text, met)
        self.text:SetText(text)
        self.met = met
        local w, h
        if opts.icon then
            UI.Textures.ApplyOrDot(self.status, opts.icon, iconSize)
            self.text:SetTextColor(UI.Style.Color("white"))
            Fit()
            return
        end
        if met then
            w, h = UI.Textures.ApplyDone(self.status, iconSize)
        else
            UI.Textures.Apply(self.status, "lockQuest")
            w = UI.Textures.DrawSize("lockQuest", iconSize)
            h = w
        end
        self.status:SetSize(w, h)
        self.text:SetTextColor(UI.Style.Color(met and "white" or "red"))
        Fit()
    end
    UI.HoverWash(line)

    return line
end
