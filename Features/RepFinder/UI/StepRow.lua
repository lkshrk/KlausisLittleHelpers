local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local ROW_WIDTH, STEP_HEIGHT = 322, 18
local MARK_SIZE, NUM_X, NUM_W, NAME_X = 14, 14, 14, 31
local REP_RIGHT, NAME_GAP, LOSS_SIZE, LOSS_GAP = -10, 6, R.UI.Layout.SMALL_ICON, 3
local DOT_SIZE = 4

local function MarkTodo(mark)
    if UI.Textures.Apply(mark, "stepTodo") then return MARK_SIZE, MARK_SIZE end
    mark:SetColorTexture(R.UI.Style.Color("grey"))
    return DOT_SIZE, DOT_SIZE
end

local function SetMark(row, step, rec)
    local mark, kind = row.mark, step.state
    if kind == "todo" and step.ownGate then kind = "gate" end
    local w, h, x, y = MARK_SIZE, MARK_SIZE, 0, 0
    mark:SetVertexColor(1, 1, 1, 1)
    if kind == "done" then
        w, h = R.UI.MarkDone(mark, MARK_SIZE)
    elseif kind == "current" then
        local name = rec and R.UI.QuestIcon(rec) or "questAvailable"
        UI.Textures.Apply(mark, name)
        w, h = UI.Textures.DrawDims(name, MARK_SIZE)
        x, y = UI.Textures.GlyphOffset(name, w)
    elseif kind == "gate" then
        UI.Textures.Apply(mark, "lockQuest")
    else
        w, h = MarkTodo(mark)
    end
    mark:SetSize(w, h)
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", row, "LEFT", MARK_SIZE / 2 + x, y)
    row.markKind = kind
end

local function StepTooltip(row)
    local step = row.step
    if not step then return nil end
    local lines = { { left = step.name or "", gold = true } }
    if step.ownGate and step.gateReason then lines[#lines + 1] = { left = step.gateReason } end
    if step.rep == nil then
        lines[#lines + 1] = { left = "No reward data", grey = true }
    elseif row.inert then
        lines[#lines + 1] = { left = R.UI.RepText(step.rep) .. " reputation" }
    end
    if #lines == 1 and not UI.IsCut(row.title, row:TitleRoom()) then return nil end
    return lines
end

function R.UI.StepRow(parent, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(ROW_WIDTH, STEP_HEIGHT)
    row.width = ROW_WIDTH
    R.UI.RowHighlight(row)
    row.mark = row:CreateTexture(nil, "ARTWORK")
    row.mark:SetSize(MARK_SIZE, MARK_SIZE)
    row.mark:SetPoint("CENTER", row, "LEFT", MARK_SIZE / 2, 0)
    row.num = S.Text(row, "small")
    row.num:SetPoint("LEFT", row, "LEFT", NUM_X, 0)
    row.num:SetWidth(NUM_W)
    row.num:SetJustifyH("RIGHT")
    row.rep = S.Text(row, "small")
    row.rep:SetPoint("RIGHT", row, "RIGHT", REP_RIGHT, 0)
    row.rep:SetJustifyH("RIGHT")
    row.rep:SetWordWrap(false)
    row.repSlot = R.UI.RepSlot(S.Text(row, "small"))
    row.loss = R.UI.LossButton(row, LOSS_SIZE)
    row.loss:SetPoint("RIGHT", row.rep, "LEFT", -LOSS_GAP, 0)
    row.title = S.Text(row, "small")
    row.title:SetPoint("LEFT", row, "LEFT", NAME_X, 0)
    row.title:SetPoint("RIGHT", row.rep, "LEFT", -NAME_GAP, 0)
    row.title:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        if self.stepRec and handlers.onSelect then handlers.onSelect(self.stepRec) end
    end)
    row:HookScript("OnEnter", function(self)
        local lines = StepTooltip(self)
        if lines then UI.ShowLinesTooltip(self, lines) end
    end)
    row:HookScript("OnLeave", function() UI.HideTooltip() end)

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
    end

    function row:TitleRoom()
        local right = self.rep:GetWidth() - REP_RIGHT + NAME_GAP
        if self.loss:IsShown() then right = right + self.loss:GetWidth() + LOSS_GAP end
        return self.width - NAME_X - right
    end

    function row:Update(step, index, fm, view, repId)
        local rec = R.Rec(fm, step.id)
        local current = step.state == "current"
        self.step, self.stepRec, self.repId = step, rec, repId
        SetMark(self, step, rec)
        self.num:SetText(index and (index .. ".") or "")
        self.title:SetText(step.name or "")
        local tone = current and "white" or "grey"
        self.num:SetTextColor(S.Color(tone))
        self.title:SetTextColor(S.Color(tone))
        self.rep:SetText(R.UI.RepText(step.rep))
        self.rep:SetWidth(math.ceil(math.max(UI.TextWidth(self.repSlot), UI.TextWidth(self.rep))))
        self.rep:SetTextColor(S.Color(step.state == "done" and "grey" or R.UI.RepColor(step.rep)))
        self.loss:SetLosses(step.losses)
        self.title:SetPoint("RIGHT", self.loss:IsShown() and self.loss or self.rep, "LEFT", -NAME_GAP, 0)
        self.inert = rec == nil
        self.hlColor = { S.DifficultyColor(rec and R.UI.QuestLevel(rec)) }
        local sel = view and view.selected and fm.faction and view.selected[fm.faction.id]
        self.selected = rec ~= nil and sel == step.id and step.id ~= repId
        self:Paint()
    end

    return row
end

function R.UI.AlsoLabel(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(ROW_WIDTH, STEP_HEIGHT)
    f.width = ROW_WIDTH
    f.label = R.UI.Style.Text(f, "small", "grey")
    f.label:SetPoint("LEFT", f, "LEFT", NAME_X, 0)
    f.label:SetText("Also unlocks")
    function f:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
    end
    return f
end
