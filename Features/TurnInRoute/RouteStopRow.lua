local _, ns = ...
local UI, RR = ns.UI, ns.RouteRows

local ROW_H, NUM_X, NUM_W, TEXT_X, TITLE_TOP, SUB_TOP, LINE1_Y = 36, 6, 26, 50, -4, -20, -10
local DEFAULT_ICON = "questActive"

local function Build(row)
    local S, Lay = UI.Style, UI.Layout
    row.content = CreateFrame("Frame", nil, row)
    row.content:SetAllPoints(row)
    row.number = S.Text(row.content, "body", "gold")
    row.number:SetPoint("TOPLEFT", row, "TOPLEFT", NUM_X, TITLE_TOP)
    row.icon = row.content:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "TOPLEFT", NUM_X + NUM_W + Lay.STATUS_ICON / 2, LINE1_Y)
    row.title = S.Text(row.content, "body", "white")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, TITLE_TOP)
    row.title:SetWordWrap(false)
    row.title:SetJustifyH("LEFT")
    row.sub = S.Text(row.content, "small", "grey")
    row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, SUB_TOP)
    row.sub:SetWordWrap(false)
    row.sub:SetJustifyH("LEFT")
end

local function PaintIcon(row)
    local name = row.iconName or DEFAULT_ICON
    row.icon.iconName = name
    UI.Textures.ApplyOrDot(row.icon, name, UI.Layout.STATUS_ICON)
end

local function Create(parent, handlers)
    local row = CreateFrame("Button", nil, parent)
    row.width = 0
    row:SetHeight(ROW_H)
    row.hl = UI.HoverWash(row, { manual = true })
    function row:Paint()
        local lit = self.selected or self.hover
        self.hl:SetShown(lit and true or false)
        if not lit then return end
        if self.selected then
            local r, g, b = UI.Accent()
            self.hl:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
        else
            self.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
        end
    end
    Build(row)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        if not self.leg then return end
        local lines = RR.Tooltip(self.leg, self.view)
        lines[1].gold = true
        UI.ShowLinesTooltip(self, lines)
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        self:Paint()
        UI.HideTooltip()
    end)
    row:SetScript("OnClick", function(self)
        if not self.leg then return end
        if IsControlKeyDown() then handlers.onSkip(self.leg) else handlers.onArrow(self.leg) end
    end)
    UI.OnLooksChanged(function()
        if row.leg then PaintIcon(row); row:Paint() end
    end)

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
        local room = math.max(1, w - TEXT_X - UI.Layout.LABEL_X)
        self.title:SetWidth(room)
        self.sub:SetWidth(room)
    end

    function row:Update(block, view)
        local stop = block.stop
        self.leg, self.view, self.selected = block.leg, view, block.current == true
        self.iconName = stop.icon
        self.number:SetText(stop.number .. ".")
        self.title:SetText(stop.name or "")
        local quests = UI.Plural(#block.quests, "1 quest", "%d quests")
        local zone = stop.zone
        self.sub:SetText((zone and zone ~= "") and (zone .. UI.Style.SEP .. quests) or quests)
        PaintIcon(self)
        self:Paint()
    end

    return row
end

ns.RouteStopRow = Create
