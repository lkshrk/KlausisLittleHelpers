local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage

local STRETCH = "UIMenuButtonStretchTemplate"
local BUTTON_H, BUTTON_W, GEAR, STATUS_H, TARGET_MAX, MAX_LETTERS = 22, 78, 20, 18, 200, 64
local TEXT_INSET, ARROW_ROOM = 6, 24

local function Tip(title, detail)
    return { { left = title, gold = true }, { left = detail, grey = true } }
end

local function BuildTarget(c, handlers)
    local S, P = UI.Style, UI.Palette
    local host = CreateFrame("Button", nil, c)
    host:SetHeight(BUTTON_H)
    local fill = UI.PanelFill(host, "BACKGROUND", P.raise)
    fill:SetAllPoints(host)
    local border = UI.Border(host, P.line[1], P.line[2], P.line[3], 1)
    UI.SkinReplaces(host, fill, border)

    local box = CreateFrame("EditBox", nil, host)
    box:SetPoint("TOPLEFT", host, "TOPLEFT", TEXT_INSET, -1)
    box:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2, 1)
    box:SetAutoFocus(false)
    box:SetMaxLetters(MAX_LETTERS)
    S.SetText(box, "body")
    box:SetTextInsets(0, ARROW_ROOM, 0, 0)
    box:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local text = self:GetText()
        local clean = handlers.clean(text)
        if clean ~= text then self:SetText(clean) end
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        handlers.onSubmit()
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnter", function(self)
        host:LockHighlight()
        UI.ShowLinesTooltip(self, { { left = "Amount to gain", gold = true }, { left = "For example 5800. Press Enter to search." } })
    end)
    box:SetScript("OnLeave", function()
        host:UnlockHighlight()
        UI.HideTooltip()
    end)
    host:SetScript("OnClick", function() box:SetFocus() end)
    UI.SkinButton(host)

    local arrow = CreateFrame("Button", nil, host)
    arrow:SetSize(BUTTON_H, BUTTON_H)
    arrow:SetPoint("RIGHT", host, "RIGHT", 0, 0)
    arrow.tex = arrow:CreateTexture(nil, "OVERLAY")
    arrow.tex:SetSize(UI.Layout.STATUS_ICON, UI.Layout.STATUS_ICON)
    arrow.tex:SetPoint("CENTER")
    arrow.tex:SetAlpha(UI.IDLE_ALPHA)
    UI.SetArrowTexture(arrow.tex)
    UI.OnLooksChanged(function() UI.SetArrowTexture(arrow.tex) end)
    arrow:SetScript("OnClick", function() UI.DropdownMenu(host, handlers.standingItems()) end)
    arrow:SetScript("OnEnter", function(self)
        self.tex:SetAlpha(1)
        UI.ShowLinesTooltip(self, Tip("Pick a standing", "Fills in the reputation needed to reach it."))
    end)
    arrow:SetScript("OnLeave", function(self)
        self.tex:SetAlpha(UI.IDLE_ALPHA)
        UI.HideTooltip()
    end)
    host.box, host.arrow = box, arrow
    c.target, c.box, c.arrow = host, box, arrow
end

local function Create(parent, width, handlers)
    local S, Lay = UI.Style, UI.Layout
    local c = CreateFrame("Frame", nil, parent)
    local rowY = -(STATUS_H + Lay.ROW_GAP)
    c:SetSize(width, STATUS_H + Lay.ROW_GAP + BUTTON_H)
    c.status = S.Text(c, "body", "white")
    c.status:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    c.status:SetWidth(width)
    c.status:SetHeight(STATUS_H)
    c.status:SetWordWrap(false)
    c.statusHit = CreateFrame("Button", nil, c)
    c.statusHit:SetAllPoints(c.status)
    c.statusHit:EnableMouse(true)
    c.statusWash = UI.HoverWash(c.statusHit, { manual = true })
    function c:SetLink(linked, name)
        self.linked, self.linkName = linked and true or false, name
        if not linked then self.statusWash:Hide() end
    end
    c.statusHit:SetScript("OnEnter", function(self)
        local cut = UI.IsCut(c.status, c.status:GetWidth())
        if c.linked then
            c.statusWash:Show()
            local lines = { { left = "Open in Reputation", gold = true } }
            lines[2] = { left = c.linkName or "The trade camp faction.", grey = true }
            if cut then lines[#lines + 1] = { left = c.status:GetText(), grey = true } end
            UI.ShowLinesTooltip(self, lines)
        elseif cut then
            UI.ShowTooltip(self, c.status:GetText())
        end
    end)
    c.statusHit:SetScript("OnClick", function(_, button)
        if button == "LeftButton" and c.linked then handlers.onStatus() end
    end)
    c.statusHit:SetScript("OnLeave", function()
        c.statusWash:Hide()
        UI.HideTooltip()
    end)

    local function Mode(text, mode)
        return S.Button(c, { text = text, width = BUTTON_W, template = STRETCH, onClick = function() handlers.onMode(mode) end })
    end
    c.rep, c.favor = Mode("Rep", "rep"), Mode("Favor", "favor")
    c.rep:SetPoint("TOPLEFT", c, "TOPLEFT", 0, rowY)
    c.favor:SetPoint("LEFT", c.rep, "RIGHT", Lay.ROW_GAP, 0)

    c.gear = UI.SettingsButton(c, GEAR, handlers.onSettings)
    c.gear:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, rowY - (BUTTON_H - GEAR) / 2)

    c.search = S.Button(c, { text = "Search", width = BUTTON_W, template = STRETCH,
        onClick = function() handlers.onSearch() end,
        tooltip = function(self) return self.tipLines end })

    BuildTarget(c, handlers)
    c.target:SetPoint("LEFT", c.favor, "RIGHT", Lay.GROUP_GAP, 0)
    local room = width - 2 * BUTTON_W - Lay.ROW_GAP - GEAR - BUTTON_W - 3 * Lay.GROUP_GAP
    c.target:SetWidth(math.max(BUTTON_W, math.min(TARGET_MAX, room)))
    c.search:SetPoint("LEFT", c.target, "RIGHT", Lay.GROUP_GAP, 0)

    function c:Update(ds)
        local rep = ds.mode == "rep"
        self.status:SetText(ds.status or "")
        self.rep:SetPressed(rep)
        self.favor:SetPressed(ds.mode == "favor")
        self.arrow:SetShown(rep)
        self.box:SetTextInsets(0, rep and ARROW_ROOM or 0, 0, 0)
        local label = ds.searchText or "Search"
        self.search:SetText(label)
        self.search:SetActive(ds.searchActive and true or false)
        self.search.tipLines = ds.searchTip and Tip(label, ds.searchTip) or nil
    end

    return c
end

WP.UI.Controls = Create
