local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local ROW_WIDTH, ROW_HEIGHT = 322, 36
local ICON_X, ICON_Y, ICON_SIZE, TEXT_X, TITLE_TOP, SUB_TOP = 8, -10, 16, 30, -4, -20
local REP_RIGHT, TITLE_GAP = -10, 6
local LOSS_SIZE, LOSS_GAP = R.UI.Layout.STATUS_ICON, 3
local CHAIN_SIZE, CHAIN_GAP, CHAIN_RAISE = 16, 4, 1
local REP_SLOT_TEXT = "+00,000"

function R.UI.QuestIcon(rec)
    if rec.state == "done" then return "stepCheck" end
    if rec.inProgress then
        if not rec.complete then return "questInProgress" end
        return rec.repeatable and "questRepeatable" or "questActive"
    end
    if not rec.canStart and not rec.awaitsItem then return "lockQuest" end
    if rec.startItem then return "questItem" end
    if rec.repeatable then return "questRepeatableNow" end
    return "questAvailable"
end

function R.UI.QuestLevel(rec)
    local q = tonumber(rec.questLevel)
    if q and q > 0 then return q end
    return tonumber(rec.level)
end
local Level = R.UI.QuestLevel

local function Chain(rec)
    return rec.entry and rec.entry.chain or rec.chain or {}
end

function R.UI.QuestSub(rec)
    if rec.state == "done" then return "Completed", false end
    if rec.reason and not rec.inProgress then return rec.reason, true end
    local level = Level(rec)
    return level and ("Level " .. level) or "", false
end

function R.UI.RepText(n)
    if n == nil then return "?" end
    if n < 0 then return "-" .. UI.FormatNumber(-n) end
    return "+" .. UI.FormatNumber(n)
end

function R.UI.RepColor(n)
    if n == nil or n == 0 then return "grey" end
    return n > 0 and "green" or "red"
end

function R.UI.LossLines(losses)
    if not (losses and losses[1]) then return nil end
    local lines = { { left = "Lowers reputation", gold = true } }
    for _, loss in ipairs(losses) do lines[#lines + 1] = { left = R.UI.Style.LossText(loss) } end
    return lines
end

local function IsChain(rec)
    return #Chain(rec) >= 2 and rec.chainRep ~= nil
end

local function OwnRep(rec, factionId)
    local rep = rec.rep or 0
    for _, loss in ipairs(rec.losses or {}) do
        if loss.id == factionId then rep = rep - (loss.amount or 0) end
    end
    return rep
end

local function ChainLosses(rec, fm)
    local out, byId = {}, {}
    local function Add(id, name, amount)
        if not byId[id] then
            byId[id] = { id = id, name = name, amount = 0 }
            out[#out + 1] = byId[id]
        end
        byId[id].amount = byId[id].amount + amount
    end
    local faction = fm and fm.faction or {}
    for _, list in ipairs({ rec.entry.chain, rec.entry.also or {} }) do
        for _, step in ipairs(list) do
            if step.state ~= "done" then
                if (step.rep or 0) < 0 then Add(faction.id, faction.name, -step.rep) end
                for _, loss in ipairs(step.losses or {}) do Add(loss.id, loss.name, loss.amount or 0) end
            end
        end
    end
    return out
end

local function RowLosses(rec, fm)
    if IsChain(rec) and rec.entry then return ChainLosses(rec, fm) end
    return rec.losses or {}
end

local function SharedName(fm, id)
    local other = R.Rec(fm, id)
    return other and (other.chainName or other.name) or ("Quest " .. id)
end

function R.UI.ChainRepLines(rec, fm)
    local sum, entry = rec.chainRep, rec.entry or {}
    local lines = {
        { left = rec.chainName or rec.name or "", gold = true },
        { left = "Still to earn: " .. R.UI.RepText(sum.remaining) },
        { left = "Whole chain: " .. R.UI.RepText(sum.total) },
        { left = ("%s of %s quests completed"):format(UI.FormatNumber(sum.done or 0), UI.FormatNumber(sum.count or 0)) },
    }
    if (sum.unknown or 0) > 0 then
        lines[#lines + 1] = { left = R.UI.Plural(sum.unknown, "1 quest without reward data", "%d quests without reward data"), grey = true }
    end
    if (entry.ownGates or 0) > 0 then
        lines[#lines + 1] = { left = R.UI.Plural(entry.ownGates, "1 step has its own requirement", "%d steps have their own requirement"), grey = true }
    end
    for _, id in ipairs(entry.sharedWith or {}) do
        lines[#lines + 1] = { left = "Shared with the " .. SharedName(fm, id) .. " chain", grey = true }
    end
    return lines
end

function R.UI.RowHighlight(row)
    row.hl = UI.HoverWash(row, { manual = true })
    function row:Paint()
        local lit = self.selected or (self.hover and not self.inert)
        self.hl:SetShown(lit and true or false)
        if lit then
            local c = self.hlColor or { 1, 1, 1 }
            if self.selected then self.hl:SetColorTexture(c[1], c[2], c[3], UI.SELECTED_ALPHA) else self.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA) end
        end
        if self.OnPaint then self:OnPaint() end
    end
    row:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    row:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
end

local function HoverChild(row, b, tooltip)
    b:SetScript("OnEnter", function(self)
        row.hover = true
        row:Paint()
        local lines = tooltip(self)
        if lines then UI.ShowLinesTooltip(self, lines) end
    end)
    b:SetScript("OnLeave", function()
        row.hover = false
        row:Paint()
        UI.HideTooltip()
    end)
    b:SetScript("OnClick", function() row:GetScript("OnClick")(row) end)
end

function R.UI.PaintLoss(icon, size, relativeTo, relativePoint, x, y)
    local gx, gy = 0, 0
    if UI.Textures.Apply(icon, "repLoss") then
        gx, gy = UI.Textures.GlyphOffset("repLoss", size)
    else
        icon:SetColorTexture(R.UI.Style.Color("red"))
    end
    icon:SetSize(size, size)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", relativeTo, relativePoint, (x or 0) + gx, (y or 0) + gy)
end

function R.UI.RepSlot(fs)
    fs:SetText(REP_SLOT_TEXT)
    fs:Hide()
    return fs
end

function R.UI.LossButton(row, size)
    local b = CreateFrame("Button", nil, row)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    HoverChild(row, b, function(self) return R.UI.LossLines(self.losses) end)
    function b:SetLosses(losses)
        self.losses = losses
        local shown = losses ~= nil and losses[1] ~= nil
        if shown then R.UI.PaintLoss(self.icon, size, self, "CENTER") end
        self:SetShown(shown)
    end
    b:Hide()
    return b
end

local function ChainButton(row, handlers)
    local b = UI.IconButton(row, { icon = "chain", size = CHAIN_SIZE, iconSize = CHAIN_SIZE, idleAlpha = UI.IDLE_ALPHA,
        onClick = function()
            if row.rec and handlers.onChain then handlers.onChain(row.rec) end
        end })
    b:SetPoint("TOPLEFT", row.title, "TOPRIGHT", CHAIN_GAP, CHAIN_RAISE)
    b:HookScript("OnEnter", function(self)
        row.hover = true
        row:Paint()
        local rec = row.rec or {}
        UI.ShowLinesTooltip(self, {
            { left = rec.chainName or rec.name or "", gold = true },
            { left = self.expanded and "Click to hide the quest chain" or "Click to show the quest chain", grey = true },
        })
    end)
    b:HookScript("OnLeave", function()
        row.hover = false
        row:Paint()
    end)
    function b:Refresh()
        self.idleAlpha = (self.expanded or row.hover) and 1 or UI.IDLE_ALPHA
        self:SetIcon(self.expanded and "chainOpen" or "chain")
        self.icon:SetDesaturated(not self.expanded)
    end
    function b:SetExpanded(on)
        self.expanded = on and true or false
        self:Refresh()
    end
    UI.OnLooksChanged(function() b:Refresh() end)
    return b
end

local function Fit(fs, avail)
    return math.max(1, math.min(math.ceil(UI.TextWidth(fs)), avail))
end

local function Build(row, handlers)
    local S = R.UI.Style
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", ICON_X, ICON_Y)
    row.title = S.Text(row, "body", "gold")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, TITLE_TOP)
    row.title:SetWordWrap(false)
    row.chainButton = ChainButton(row, handlers)
    row.sub = S.Text(row, "small")
    row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, SUB_TOP)
    row.sub:SetWordWrap(false)
    row.subState = S.Text(row, "small")
    row.subState:SetPoint("LEFT", row.sub, "RIGHT", 0, 0)
    row.subState:SetWordWrap(false)
    row.repBox = CreateFrame("Button", nil, row)
    row.repBox:SetPoint("TOPRIGHT", row, "TOPRIGHT", REP_RIGHT, TITLE_TOP)
    row.rep = S.Text(row.repBox, "body", "green")
    row.rep:SetPoint("RIGHT", row.repBox, "RIGHT", 0, 0)
    row.rep:SetJustifyH("RIGHT")
    row.repSlot = R.UI.RepSlot(S.Text(row.repBox, "body"))
    HoverChild(row, row.repBox, function() return row.rec and IsChain(row.rec) and R.UI.ChainRepLines(row.rec, row.fm) or nil end)
    row.loss = R.UI.LossButton(row, LOSS_SIZE)
    row.loss:SetPoint("RIGHT", row.repBox, "LEFT", -LOSS_GAP, 0)
end

local function SetLine2(row, rec)
    local S = R.UI.Style
    local state, blocked = R.UI.QuestSub(rec)
    row.blocked = blocked
    local named = IsChain(rec) and rec.chainName ~= nil and rec.state ~= "done"
    if named then
        row.sub:SetText(S.Hex(S.Color("grey")) .. "Next:|r " .. (rec.name or ""))
        row.sub:SetTextColor(S.Color("white"))
        row.subState:SetText(state ~= "" and (S.SEP .. state) or "")
        row.subState:SetTextColor(S.Color(rec.state == "done" and "green" or blocked and "red" or "white"))
    else
        row.sub:SetText(state)
        row.sub:SetTextColor(S.Color(rec.state == "done" and "green" or blocked and "red" or "white"))
        row.subState:SetText("")
    end
    row.subState:SetShown(named and state ~= "")
end

local function Layout(row)
    local repW = math.ceil(math.max(UI.TextWidth(row.repSlot), UI.TextWidth(row.rep)))
    row.repBox:SetSize(repW, math.ceil(row.rep:GetStringHeight()))
    local right = row.width + REP_RIGHT - repW
    if row.loss:IsShown() then right = right - LOSS_SIZE - LOSS_GAP end
    local avail = right - TITLE_GAP - TEXT_X
    if row.chainButton:IsShown() then avail = avail - CHAIN_SIZE - CHAIN_GAP end
    row.title:SetWidth(Fit(row.title, avail))
    local line = row.width + REP_RIGHT - TEXT_X
    if not row.subState:IsShown() then
        row.sub:SetWidth(Fit(row.sub, line))
        return
    end
    local stateW = math.ceil(UI.TextWidth(row.subState))
    local subW = Fit(row.sub, line - math.min(stateW, math.floor(line / 2)))
    row.sub:SetWidth(subW)
    row.subState:SetWidth(math.max(1, math.min(stateW, line - subW)))
end

function R.UI.QuestRow(parent, handlers)
    handlers = handlers or {}
    local S = R.UI.Style
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row.width = ROW_WIDTH
    R.UI.RowHighlight(row)
    Build(row, handlers)
    row:HookScript("OnEnter", function(self)
        local sub, state = self.sub, self.subState
        local cut = UI.IsCut(self.title) or UI.IsCut(sub) or (state:IsShown() and UI.IsCut(state))
        if not (self.rec and cut) then return end
        local tail = state:IsShown() and state:GetText() or nil
        local line2 = sub:GetText() or ""
        if tail then
            line2 = line2 .. (self.blocked and S.Wrap(tail, S.Color("red")) or tail)
        elseif self.blocked then
            line2 = S.Wrap(line2, S.Color("red"))
        end
        UI.ShowLinesTooltip(self, { { left = self.title:GetText(), gold = true }, { left = line2 } })
    end)
    row:HookScript("OnLeave", function() UI.HideTooltip() end)
    row:SetScript("OnClick", function(self)
        if self.rec and handlers.onSelect then handlers.onSelect(self.rec) end
    end)
    function row:OnPaint()
        self.chainButton:Refresh()
    end

    function row:SetRowWidth(w, later)
        self.width = w
        self:SetWidth(w)
        if self.rec and not later then Layout(self) end
    end
    function row:Update(rec, fm, view)
        self.rec, self.fm = rec, fm
        local factionId = fm and fm.faction and fm.faction.id
        local name = R.UI.QuestIcon(rec)
        if rec.state == "done" then
            local w, h = R.UI.MarkDone(self.icon, ICON_SIZE)
            self.icon:SetSize(w, h)
        else
            UI.Textures.ApplyOrDot(self.icon, name, ICON_SIZE)
        end
        local chain = IsChain(rec)
        self.title:SetText((chain and rec.chainName) or rec.name or "")
        local r, g, b = S.DifficultyColor(Level(rec))
        self.title:SetTextColor(r, g, b, 1)
        self.hlColor = self.hlColor or {}
        self.hlColor[1], self.hlColor[2], self.hlColor[3] = r, g, b
        SetLine2(self, rec)
        local rep = chain and rec.chainRep.remaining or OwnRep(rec, factionId)
        self.rep:SetText(R.UI.RepText(rep))
        self.rep:SetTextColor(S.Color(R.UI.RepColor(rep)))
        self.loss:SetLosses(RowLosses(rec, fm))
        local entry = rec.entry
        local expanded = view and view.expanded and view.expanded[entry and entry.key or rec.id]
        self.chainButton:SetShown(#Chain(rec) >= 2)
        self.chainButton:SetExpanded(expanded)
        self.selected = view and view.selected and factionId and view.selected[factionId] == rec.id or false
        Layout(self)
        self:Paint()
    end

    return row
end
