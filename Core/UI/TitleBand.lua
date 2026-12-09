local _, ns = ...
local UI = ns.UI

local TITLE_GAP, ACTION_GAP, MIN_SUMMARY = 12, 8, 120

function UI.TitleBand(page)
    local S, G = UI.Style, UI.Grid
    local band = CreateFrame("Frame", nil, page)
    band:SetSize(G.Width(G.COLS), G.BAND_H)
    band:SetPoint("TOPLEFT", page, "TOPLEFT", UI.Layout.PAD, -G.BAND_TOP)

    band.title = S.Text(band, "title", "gold")
    band.title:SetPoint("LEFT", band, "LEFT", 0, 0)
    band.title:SetWordWrap(false)
    band.summary = S.Text(band, "body", "white")
    band.summary:SetPoint("LEFT", band.title, "RIGHT", TITLE_GAP, 0)
    band.summary:SetWordWrap(false)
    band.summaryHit = CreateFrame("Frame", nil, band)
    band.summaryHit:EnableMouse(true)
    band.summaryHit:SetPoint("LEFT", band, "LEFT", 0, 0)

    local actions, plain = {}, ""
    local hit = band.summaryHit

    local function Tip()
        if band.summaryTip then
            local lines = band.summaryTip
            if band.titleCut then
                lines = { unpack(lines) }
                lines[#lines + 1] = { left = band.title:GetText(), grey = true }
            end
            UI.ShowLinesTooltip(hit, lines)
            return
        end
        local parts = {}
        if band.titleCut then parts[#parts + 1] = band.title:GetText() end
        if plain ~= "" and UI.IsCut(band.summary) then parts[#parts + 1] = plain end
        if #parts > 0 then UI.ShowTooltip(hit, table.concat(parts, "\n")) else UI.HideTooltip() end
    end

    local function Retip()
        if hit.hover then Tip() end
    end

    local function Layout()
        local right, prev = band:GetWidth(), nil
        for _, f in ipairs(actions) do
            if f:IsShown() then
                f:ClearAllPoints()
                f:SetPoint("RIGHT", prev or band, prev and "LEFT" or "RIGHT", prev and -ACTION_GAP or 0, 0)
                right = right - f:GetWidth() - ACTION_GAP
                prev = f
            end
        end
        local full = UI.TextWidth(band.title)
        local titleW = math.max(1, math.min(full, right - TITLE_GAP - MIN_SUMMARY))
        band.title:SetWidth(titleW)
        band.titleCut = titleW < full
        local width = math.max(1, right - titleW - TITLE_GAP)
        band.summary:SetWidth(width)
        hit:SetSize(math.min(titleW + TITLE_GAP + width, math.max(1, right)), band:GetHeight())
        Retip()
    end
    band.Layout = Layout

    function band:OnLooksChanged()
        Layout()
    end
    UI.OnLooksChanged(band)

    function band:SetTitle(text)
        self.title:SetText(text or "")
        Layout()
    end

    function band:SetSummary(main, rest)
        main = main or ""
        if rest and rest ~= "" then
            local hex = UI.HexCode(S.Color("grey"))
            plain = main .. S.SEP .. rest
            self.summary:SetText(main .. S.SEP .. "|cff" .. hex .. rest .. "|r")
        else
            plain = main
            self.summary:SetText(main)
        end
        Retip()
    end

    function band:SetSummaryTip(lines)
        self.summaryTip = lines
        Retip()
    end

    function band:SetActions(list)
        list = list or {}
        local keep = {}
        for _, f in ipairs(list) do keep[f] = true end
        for _, f in ipairs(actions) do
            if not keep[f] then f:Hide() end
        end
        for _, f in ipairs(list) do f:Show() end
        actions = { unpack(list) }
        Layout()
    end

    function band:Actions()
        local shown = {}
        for _, f in ipairs(actions) do
            if f:IsShown() then shown[#shown + 1] = f end
        end
        return shown
    end

    hit:SetScript("OnEnter", function(self)
        self.hover = true
        Tip()
    end)
    hit:SetScript("OnLeave", function(self)
        self.hover = false
        UI.HideTooltip()
    end)
    hit:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)

    Layout()
    return band
end
