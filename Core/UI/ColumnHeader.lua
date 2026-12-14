local _, ns = ...
local UI = ns.UI

local ARROW_GAP = 2
local ARROWS = { asc = "sortAsc", desc = "sortDesc" }

local function Tip(h)
    local spec = h.spec
    if not (spec and spec.onClick) then return UI.HideTooltip() end
    UI.ShowLinesTooltip(h, {
        { left = "Sort by " .. spec.text, gold = true },
        { left = spec.sort and "Click to reverse." or "Click again to reverse.", grey = true },
    })
end

local function Leave(h)
    if not h.hover then return end
    h.hover = false
    h.wash:Hide()
    UI.HideTooltip()
end

function UI.ColumnHeader(parent)
    local S = UI.Style
    local h = CreateFrame("Button", nil, parent)
    h.columnHeader = true
    h:SetHeight(UI.Layout.HEADER_H)
    h.wash = UI.HoverWash(h, { manual = true })
    h.label = S.Text(h, "small", "grey")
    h.label:SetWordWrap(false)
    h.label.columnHead = h
    h.arrow = h:CreateTexture(nil, "ARTWORK")
    h.arrow:Hide()

    h:SetScript("OnEnter", function(self)
        self.hover = true
        self.wash:Show()
        Tip(self)
    end)
    h:SetScript("OnLeave", Leave)
    h:SetScript("OnHide", Leave)
    h:SetScript("OnClick", function(self)
        local spec = self.spec
        if spec and spec.onClick then spec.onClick(spec.key) end
    end)

    function h:SetColumn(spec, base, edge)
        local L = UI.Layout
        self.spec = spec
        local active = ARROWS[spec.sort]
        if active then S.SetText(self.label, "small", "white") else S.SetText(self.label, "small", "grey") end
        self.label:SetText(spec.text or "")
        local textW = math.max(1, UI.TextWidth(self.label))
        self.label:SetWidth(textW)
        local room = spec.onClick and (L.SMALL_ICON + ARROW_GAP) or 0
        self:SetWidth(textW + room)
        self:EnableMouse(spec.onClick ~= nil)
        if not spec.onClick then Leave(self) end

        local leftward = spec.left ~= nil
        local x = leftward and (base + spec.left) or (edge - spec.right)
        self:ClearAllPoints()
        self.label:ClearAllPoints()
        self.arrow:ClearAllPoints()
        if leftward then
            self:SetPoint("LEFT", parent, "LEFT", x, 0)
            self.label:SetPoint("LEFT", self, "LEFT", 0, 0)
            self.arrow:SetPoint("LEFT", self.label, "RIGHT", ARROW_GAP, 0)
        else
            self:SetPoint("RIGHT", parent, "LEFT", x, 0)
            self.label:SetPoint("RIGHT", self, "RIGHT", 0, 0)
            self.arrow:SetPoint("RIGHT", self.label, "LEFT", -ARROW_GAP, 0)
        end

        self.arrow.iconName = active
        if active and spec.onClick and UI.Textures.Apply(self.arrow, active) then
            self.arrow:SetSize(UI.Textures.DrawDims(active, L.SMALL_ICON))
            self.arrow:Show()
        else
            self.arrow:Hide()
        end
        if self.hover then Tip(self) end
        return leftward and x or (x - textW - room)
    end

    return h
end
