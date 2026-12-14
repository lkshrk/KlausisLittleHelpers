local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage

local function PlainText(text)
    return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Columns(row, entry)
    local gap = UI.Layout.GROUP_GAP
    local pad = WP.UI.Layout.LINE_PAD
    local x = 0
    local rightW, extraW = row.rightW, row.extraW
    if not rightW then
        rightW = (entry.right or "") ~= "" and UI.TextWidth(row.right) or 0
        extraW = (entry.extra or "") ~= "" and UI.TextWidth(row.extra) or 0
    end
    row.extra:ClearAllPoints()
    row.extra:SetPoint("TOPRIGHT", row, "TOPRIGHT", x, -pad)
    if extraW > 0 then x = x - extraW - gap end
    row.right:ClearAllPoints()
    row.right:SetPoint("TOPRIGHT", row, "TOPRIGHT", x, -pad)
    if rightW > 0 then x = x - rightW - gap end
    return -x
end

local function Create(parent, width)
    local S = UI.Style
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(width)
    row.hl = UI.HoverWash(row, { manual = true })
    row.text = S.Text(row, "body", "white")
    row.text:SetWordWrap(true)
    row.right = S.Text(row, "body", "white")
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)
    row.extra = S.Text(row, "body", "grey")
    row.extra:SetJustifyH("RIGHT")
    row.extra:SetWordWrap(false)

    row:SetScript("OnEnter", function(self)
        if not self.hoverable then return end
        self.hl:Show()
        if self.quest then
            local lines, extra = self.quest.lines, {}
            for i = 2, #lines do extra[#extra + 1] = { lines[i].left, lines[i].grey and "grey" or "white" } end
            if not UI.ShowQuestTooltip(self, self.quest.id, extra) then UI.ShowLinesTooltip(self, lines) end
        elseif self.itemID then
            UI.ShowItemTooltip(self, self.itemID, self.tip)
        elseif self.tip then
            UI.ShowLinesTooltip(self, { { left = PlainText(self.text:GetText()), gold = true }, { left = self.tip } })
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hl:Hide()
        UI.HideTooltip()
    end)

    row:SetScript("OnMouseUp", function(self)
        if self.quest then UI.LinkQuest(self.quest.id) end
    end)

    function row:SetColumns(rightW, extraW)
        self.rightW, self.extraW = rightW or 0, extraW or 0
    end

    function row:Set(entry)
        local pad = WP.UI.Layout.LINE_PAD
        local indent = entry.indent and WP.UI.Layout.INDENT or 0
        self.itemID, self.tip, self.quest = entry.itemID, entry.tooltip, entry.quest
        self.hoverable = self.itemID ~= nil or self.tip ~= nil or self.quest ~= nil
        self.inert = not self.hoverable
        self:EnableMouse(self.hoverable)
        self.hl:Hide()
        self.right:SetText(entry.right or "")
        self.extra:SetText(entry.extra or "")
        local columns = Columns(self, entry)
        self.text:ClearAllPoints()
        self.text:SetPoint("TOPLEFT", self, "TOPLEFT", indent, -pad)
        self.text:SetWidth(math.max(1, width - indent - columns))
        self.text:SetTextColor(UI.Style.Color(entry.grey and "grey" or "white"))
        self.text:SetText(entry.text or entry.label or "")
        local h = math.max(self.text:GetStringHeight(), self.right:GetStringHeight(), self.extra:GetStringHeight()) + pad * 2
        self:SetHeight(h)
        return h
    end

    return row
end

WP.UI.LineRow = Create
