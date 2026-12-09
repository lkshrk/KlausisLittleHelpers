local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local PAD_X, TITLE_TOP, REP_MID, META_TOP, RULE_TOP = R.UI.Layout.TILE_PAD, 10, 19, 34, 52
local META_INSET = PAD_X
local TITLE_GAP, LOSS_SIZE, LOSS_GAP, PIN_GAP = 8, R.UI.Layout.STATUS_ICON, 4, 6
local STATE_SIZE, STATE_ROOM = 16, 20
local STATE_WORDS = {
    stepCheck = "Completed",
    questAvailable = "To pick up now", questRepeatableNow = "Repeatable, to pick up now", lockQuest = "Not available yet",
    questItem = "Starts from an item", questInProgress = "In progress", questActive = "Ready to turn in",
    questRepeatable = "Repeatable, ready to turn in",
}
local SCROLL_TOP, SCROLL_RIGHT, SCROLL_BOTTOM = 62, 6, R.UI.Layout.BOTTOM

local function Meta(rec)
    local parts = {}
    local level = R.UI.QuestLevel(rec)
    if level then parts[1] = "Level " .. level end
    local zone = rec.giver and rec.giver.zone
    if zone then parts[#parts + 1] = zone end
    return table.concat(parts, R.UI.Style.SEP)
end

local function Rule(page)
    local rule = page:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -RULE_TOP)
    rule:SetPoint("TOPRIGHT", page, "TOPRIGHT", -PAD_X, -RULE_TOP)
    rule.OnLooksChanged = R.UI.Style.PaintRule
    rule:OnLooksChanged()
    UI.OnLooksChanged(rule)
    return rule
end

local function LossIcon(page)
    local b = CreateFrame("Button", nil, page)
    b:SetSize(LOSS_SIZE, LOSS_SIZE)
    b:SetPoint("RIGHT", page.rep, "LEFT", -LOSS_GAP, 0)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    R.UI.PaintLoss(b.icon, LOSS_SIZE, b, "CENTER")
    b:SetScript("OnEnter", function(self)
        local lines = page.rec and R.UI.LossLines(page.rec.losses)
        if lines then UI.ShowLinesTooltip(self, lines) end
    end)
    b:SetScript("OnLeave", function() UI.HideTooltip() end)
    b:Hide()
    return b
end

local function Header(page, handlers)
    local S = R.UI.Style
    page.title = S.Text(page, "heading", "gold")
    page.stateIcon = page:CreateTexture(nil, "ARTWORK")
    page.title:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X + STATE_ROOM, -TITLE_TOP)
    page.title:SetWordWrap(false)
    page.rep = S.Text(page, "heading", "green")
    page.rep:SetJustifyH("RIGHT")
    page.rep:SetPoint("RIGHT", page, "TOPRIGHT", -PAD_X, -REP_MID)
    R.UI.DetailMapButton(page, handlers)
    page.mapButton:SetPoint("LEFT", page.title, "RIGHT", PIN_GAP, 0)
    page.loss = LossIcon(page)
    page.titleHit = CreateFrame("Frame", nil, page)
    page.titleHit:SetPoint("TOPLEFT", page.title, "TOPLEFT", -STATE_ROOM, 0)
    page.titleHit:SetPoint("BOTTOMRIGHT", page.title, "BOTTOMRIGHT")
    page.titleHit:EnableMouse(true)
    page.titleHit:SetScript("OnEnter", function(self)
        if not page.rec then return end
        local lines = { { left = page.title:GetText(), gold = true }, { left = STATE_WORDS[page.stateName] } }
        local meta = page.meta
        local cut = UI.IsCut(page.title) or UI.IsCut(meta, page:GetWidth() - 2 * META_INSET)
        if cut and (meta:GetText() or "") ~= "" then
            lines[3] = { left = meta:GetText(), grey = true }
        end
        UI.ShowLinesTooltip(self, lines)
    end)
    page.titleHit:SetScript("OnLeave", function() UI.HideTooltip() end)
    page.meta = S.Text(page, "small")
    page.meta:SetPoint("TOPLEFT", page, "TOPLEFT", META_INSET, -META_TOP)
    page.meta:SetPoint("RIGHT", page, "RIGHT", -META_INSET, 0)
    page.meta:SetWordWrap(false)
    page.rule = Rule(page)
end

local function SetState(page, rec)
    local name, icon = R.UI.QuestIcon(rec), page.stateIcon
    page.stateName, icon.iconName = name, name
    local gx, gy = 0, 0
    if rec.state == "done" then
        local w, h, art = R.UI.MarkDone(icon, STATE_SIZE)
        icon:SetSize(w, h)
        icon.iconName = art
    elseif UI.Textures.ApplyOrDot(icon, name, STATE_SIZE) then
        gx, gy = UI.Textures.GlyphOffset(name, (UI.Textures.DrawDims(name, STATE_SIZE)))
    end
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", page, "TOPLEFT", PAD_X + gx, -REP_MID + gy)
end

local function SetHeader(page, rec, fm)
    local S = R.UI.Style
    page.title:SetText(rec.name or "")
    page.title:SetTextColor(S.DifficultyColor(R.UI.QuestLevel(rec)))
    SetState(page, rec)
    local net = R.UI.DetailNetRep(rec, fm)
    page.rep:SetText(R.UI.RepText(net))
    page.rep:SetTextColor(S.Color(R.UI.RepColor(net)))
    local lost = false
    for _, line in ipairs(R.UI.DetailRepLines(rec, fm) or {}) do
        if line.amount < 0 then lost = true end
    end
    page.loss:SetShown(lost)
    page.meta:SetText(Meta(rec))
end

local function FitTitle(page)
    local room = page:GetWidth() - 2 * PAD_X - UI.TextWidth(page.rep) - TITLE_GAP - page.mapButton:GetWidth() - PIN_GAP - STATE_ROOM
    if page.loss:IsShown() then room = room - LOSS_SIZE - LOSS_GAP end
    if page:GetWidth() <= 0 then room = math.huge end
    page.title:SetWidth(math.max(1, math.min(math.ceil(UI.TextWidth(page.title)), room)))
end

local function Methods(page)
    local area = page.scroll

    function page:Update(rec, fm, view)
        local same = rec and self.rec and self.rec.id == rec.id
        self.rec, self.fm, self.view = rec, fm, view
        local shown = rec ~= nil
        for _, f in ipairs({ self.stateIcon, self.title, self.titleHit, self.rep, self.meta, self.rule, self.mapButton, area }) do f:SetShown(shown) end
        self:SetShown(shown)
        if not shown then
            self.loss:Hide()
            self:ClearBody()
            return
        end
        SetHeader(self, rec, fm)
        FitTitle(self)
        self.mapButton:Update(rec)
        local offset = area:GetScroll()
        self:LayoutBody()
        if same then area:SetScroll(offset) else area:ScrollToTop() end
    end

    function page:Sections()
        return self.sections
    end

    function page:SectionText(title)
        for _, s in ipairs(self.sections) do
            if s.titleText == title then return s.text end
        end
    end

    local function Relayout()
        if not page.rec then return end
        FitTitle(page)
        local offset = area:GetScroll()
        page:LayoutBody()
        area:SetScroll(offset)
    end
    area:HookScript("OnSizeChanged", Relayout)
    UI.OnLooksChanged(function()
        if page:IsVisible() then Relayout() end
    end)
end

function R.UI.DetailPage(parent, handlers)
    handlers = handlers or {}
    local P = UI.Palette
    local page = CreateFrame("Frame", nil, parent)
    page.reqLines, page.items, page.sections, page.repLines = {}, {}, {}, {}
    page.bg = UI.PanelFill(page, "BACKGROUND", { P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA })
    page.bg:SetAllPoints()
    Header(page, handlers)
    page.scroll = UI.ScrollArea(page)
    page.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", PAD_X, -SCROLL_TOP)
    page.scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -SCROLL_RIGHT, SCROLL_BOTTOM)
    R.UI.DetailBody(page, handlers)
    Methods(page)
    return page
end
