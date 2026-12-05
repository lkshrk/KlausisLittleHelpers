local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local ROW_WIDTH, ROW_HEIGHT, STEP_HEIGHT = 322, 36, 18
local ICON_X, ICON_Y, TEXT_X, TITLE_TOP, SUB_TOP = 8, -10, 30, -4, -20
local MARK_W, MARK_GAP = 11, 3
local HOVER_ALPHA, SELECTED_ALPHA, DONE_ALPHA = 0.4, 0.8, 0.72
local HIGHLIGHT = "Interface\\QuestFrame\\UI-QuestLogTitleHighlight"

local function QuestIcon(rec)
    if rec.inProgress then return "questActive" end
    if rec.startItem then return "questItem" end
    if not rec.canStart then return "lockQuest" end
    if rec.repeatable then return "questRepeatable" end
    return "questAvailable"
end

local function Level(rec)
    return tonumber(rec.level or rec.questLevel)
end

function R.UI.QuestSub(rec)
    local S = R.UI.Style
    local rep = "+" .. UI.FormatNumber(rec.rep or 0)
    if rec.inProgress then return "In progress" .. S.SEP .. rep end
    if rec.reason then return rec.reason, true end
    local level = Level(rec)
    return level and ("Level " .. level .. S.SEP .. rep) or rep
end

local function Highlight(row)
    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetTexture(HIGHLIGHT)
    row.hl:SetBlendMode("ADD")
    row.hl:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
    row.hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 2)
    row.hl:Hide()
    function row:Paint()
        local lit = self.selected or (self.hover and not self.inert)
        self.hl:SetShown(lit and true or false)
        if lit then
            local c = self.hlColor or { 1, 1, 1 }
            self.hl:SetVertexColor(c[1], c[2], c[3], 1)
            self.hl:SetAlpha(self.selected and SELECTED_ALPHA or HOVER_ALPHA)
        end
    end
    row:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    row:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
end

local function ChainButton(row, handlers)
    local S = R.UI.Style
    local b = CreateFrame("Button", nil, row)
    b:SetSize(16, 16)
    b:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    b.glyph = S.Font(b, "GameFontNormal", "gold")
    b.glyph:SetJustifyH("CENTER")
    b.glyph:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetScript("OnClick", function()
        if row.rec and handlers.onChain then handlers.onChain(row.rec) end
    end)
    function b:SetPressed(on)
        self.pressed = on and true or false
        self.glyph:SetText(on and "-" or "+")
    end
    return b
end

function R.UI.QuestRow(parent, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row.width = ROW_WIDTH
    Highlight(row)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", ICON_X, ICON_Y)
    row.chainButton = ChainButton(row, handlers)
    row.title = S.Font(row, "GameFontNormal", "gold")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, TITLE_TOP)
    row.title:SetPoint("RIGHT", row, "RIGHT", -28, 0)
    row.title:SetWordWrap(false)
    row.sub = S.Text(row, "caption")
    row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, SUB_TOP)
    row.sub:SetPoint("RIGHT", row, "RIGHT", -28, 0)
    row.sub:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        if self.rec and handlers.onSelect then handlers.onSelect(self.rec) end
    end)

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
    end

    function row:Update(rec, fm, view)
        self.rec = rec
        local name = QuestIcon(rec)
        UI.Textures.Apply(self.icon, name)
        local size = name == "lockQuest" and 18 or UI.Textures.DrawSize(name, 16)
        self.icon:SetSize(size, size)
        self.title:SetText(rec.name or "")
        local r, g, b = S.DifficultyColor(Level(rec))
        self.title:SetTextColor(r, g, b, 1)
        self.hlColor = { r, g, b }
        local sub, blocked = R.UI.QuestSub(rec)
        self.sub:SetText(sub)
        self.sub:SetTextColor(S.Color(blocked and "red" or "white"))
        local expanded = view and view.expanded and view.expanded[rec.id]
        self.chainButton:SetPressed(expanded)
        self.chainButton:SetShown(#(rec.chain or {}) >= 2)
        self.selected = view and view.selected and fm.faction and view.selected[fm.faction.id] == rec.id or false
        self:Paint()
    end

    return row
end

function R.UI.StepRow(parent, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(ROW_WIDTH, STEP_HEIGHT)
    row.width = ROW_WIDTH
    Highlight(row)
    row.check = row:CreateTexture(nil, "ARTWORK")
    row.check:SetPoint("LEFT", row, "LEFT", 0, 0)
    local native = UI.Textures.Apply(row.check, "stepDone")
    if not native then UI.Textures.Apply(row.check, "met") end
    row.check:SetSize(native and 9 or MARK_W, native and 11 or MARK_W)
    row.arrow = S.Font(row, "GameFontNormalSmall", "gold")
    row.arrow:SetText(">")
    row.arrow:SetPoint("LEFT", row, "LEFT", 1, 0)
    row.title = S.Text(row, "caption")
    row.title:SetPoint("LEFT", row, "LEFT", MARK_W + MARK_GAP, 0)
    row.title:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.title:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        if self.stepRec and handlers.onSelect then handlers.onSelect(self.stepRec) end
    end)

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
    end

    function row:Update(step, index, fm, view)
        local rec = fm.recs and fm.recs[step.id]
        local done, current = step.state == "done", step.state == "current"
        self.step, self.stepRec = step, rec
        self.title:SetText(index .. ". " .. (step.name or ""))
        self.title:SetAlpha(current and 1 or DONE_ALPHA)
        self.check:SetShown(done)
        self.arrow:SetShown(current)
        self.inert = rec == nil
        self.hlColor = { S.DifficultyColor(rec and (rec.level or rec.questLevel)) }
        local sel = view and view.selected and fm.faction and view.selected[fm.faction.id]
        self.selected = rec ~= nil and sel == step.id
        self:Paint()
    end

    return row
end
