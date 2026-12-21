local _, ns = ...
local UI = ns.UI

local WIDTH, ICON, ICON_GAP = 52, 14, 3

function UI.MarkButton(parent, opts)
    local Style = UI.Style
    local function Tip()
        local active, line = opts.state()
        if not line or line == "" then return nil end
        local lines = { { left = "Mark all on the map", gold = true }, { left = line, grey = true } }
        if active and InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
        return lines
    end

    local width = opts.width or WIDTH
    local b = Style.Button(parent, { width = width, template = "UIMenuButtonStretchTemplate",
        tooltip = Tip,
        onClick = function()
            if opts.state() and opts.onClick then opts.onClick() end
        end })

    local function Centre()
        local group = b.pin:GetWidth() + ICON_GAP + UI.TextWidth(b.measure)
        b.pin:ClearAllPoints()
        b.pin:SetPoint("LEFT", b, "LEFT", (width - group) / 2, 0)
    end

    local face = Style.ButtonFace(b, function()
        UI.Textures.ApplyOrDot(b.pin, "mapPin", ICON)
        Centre()
    end)
    b.pin = face:CreateTexture(nil, "OVERLAY")
    UI.Textures.ApplyOrDot(b.pin, "mapPin", ICON)
    b.count = Style.Text(face, "small")
    b.count:SetJustifyH("LEFT")
    b.count:SetPoint("LEFT", b.pin, "RIGHT", ICON_GAP, 0)
    b.measure = Style.Text(face, "small")
    b.measure:SetText("00")
    b.measure:Hide()

    function b:Refresh()
        local active, _, n = opts.state()
        self.count:SetText(UI.FormatNumber(n or 0))
        self:SetActive(active and true or false)
        Centre()
    end

    return b
end
