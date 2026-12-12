local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

R.UI.DetailText = {
    objective = "Objectives", start = "Start", finish = "End", items = "Required items",
    requirements = "Requirements", reputation = "Reputation", notes = "Notes",
}
local T = R.UI.DetailText

local Lay = R.UI.Layout
local HEADING, SECTION_GAP, COLUMN_GAP, MIN_TWO_COLUMNS = 14, Lay.SECTION_GAP, Lay.COLUMN_GAP, 380
local TEXT_MAX_WIDTH, LINE_HEIGHT = 400, 18
local ITEM_X, ITEM_Y, ITEM_HEIGHT, ITEM_GAP = 0, -1, 41, Lay.ROW_GAP
local REQ_ICON, REQ_GAP = Lay.SMALL_ICON, 6
local OUTSIDE_ICON, OUTSIDE_GAP = Lay.SMALL_ICON, 4
local OUTSIDE_ICONS = { available = "questAvailable", progress = "questInProgress" }
local REP_ICON, REP_ICON_GAP, REP_AMOUNT_GAP = Lay.STATUS_ICON, 4, 6
local REP_NAME_X = REP_ICON + REP_ICON_GAP

local function NewSection(parent)
    return UI.Section(parent, { textMaxWidth = TEXT_MAX_WIDTH, headerHeight = HEADING })
end

local function MapTarget(line)
    local req = line.req
    return req and req.mappable and R.CanShowPrereqOnMap(req) and req or nil
end

local function NewReqLine(parent, handlers)
    local line = UI.RequirementLine(parent, { iconSize = REQ_ICON, gap = REQ_GAP, wrap = true })
    line:SetScript("OnMouseUp", function(_, button)
        if button ~= "LeftButton" then return end
        local req = MapTarget(line)
        if req and handlers.onPrereqMap then handlers.onPrereqMap(req) end
    end)
    line:SetScript("OnEnter", function()
        local req = MapTarget(line)
        if not req then return end
        local point, title = R.MapPoint(req.giver, R.HintFor(req.giver))
        UI.ShowLinesTooltip(line, UI.PinTooltip(title or req.giver.name, point))
    end)
    line:SetScript("OnLeave", function()
        UI.HideTooltip()
    end)
    local holder = CreateFrame("Frame", nil, line)
    holder:SetSize(OUTSIDE_ICON, OUTSIDE_ICON)
    holder:SetPoint("TOPRIGHT", line, "TOPRIGHT", 0, -(LINE_HEIGHT - OUTSIDE_ICON) / 2)
    holder.icon = holder:CreateTexture(nil, "ARTWORK")
    holder:EnableMouse(true)
    holder:SetScript("OnEnter", function(self)
        local words = line.req and line.req.stateText
        if words then UI.ShowTooltip(self, words) end
    end)
    holder:SetScript("OnLeave", function() UI.HideTooltip() end)
    function holder:SetState(name)
        local w, h = UI.Textures.DrawDims(name, OUTSIDE_ICON)
        UI.Textures.Apply(self.icon, name)
        self.icon.iconName = name
        self.icon:SetSize(w, h)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
    end
    holder:Hide()
    line.outsideIcon = holder
    return line
end

local function NewRepLine(parent)
    local S = R.UI.Style
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(LINE_HEIGHT)
    line.icon = line:CreateTexture(nil, "ARTWORK")
    line.amount = S.Text(line, "body", "green")
    line.amount:SetJustifyH("RIGHT")
    line.amount:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    line.name = S.Text(line, "body")
    line.name:SetWordWrap(false)
    line.name:SetPoint("LEFT", line, "LEFT", REP_NAME_X, 0)
    line.name:SetPoint("RIGHT", line.amount, "LEFT", -REP_AMOUNT_GAP, 0)
    line.nameHit = CreateFrame("Frame", nil, line)
    line.nameHit:SetPoint("TOPLEFT", line.name, "TOPLEFT")
    line.nameHit:SetPoint("BOTTOMRIGHT", line.name, "BOTTOMRIGHT")
    line.nameHit:EnableMouse(true)
    line.nameHit:SetScript("OnEnter", function(self)
        local room = line:GetWidth() - REP_NAME_X - REP_AMOUNT_GAP - math.ceil(UI.TextWidth(line.amount))
        if UI.IsCut(line.name, room) then UI.ShowTooltip(self, line.name:GetText()) end
    end)
    line.nameHit:SetScript("OnLeave", function() UI.HideTooltip() end)
    function line:Set(name, amount)
        self.name:SetText(name)
        self.amount:SetText(R.UI.RepText(amount))
        self.amount:SetTextColor(S.Color(R.UI.RepColor(amount)))
        local loss = amount < 0
        if loss then R.UI.PaintLoss(self.icon, REP_ICON, self, "LEFT", REP_ICON / 2, 0) end
        self.icon:SetShown(loss)
    end
    return line
end

function R.UI.DetailNetRep(rec, fm)
    local id = fm and fm.faction and fm.faction.id
    local net = rec.rep or 0
    for _, loss in ipairs(rec.losses or {}) do
        if id and loss.id == id then net = net - (loss.amount or 0) end
    end
    return net
end

function R.UI.DetailRepLines(rec, fm)
    local losses = rec.losses or {}
    if not losses[1] then return nil end
    local S = R.UI.Style
    local faction = fm and fm.faction or {}
    local out = {}
    local net = R.UI.DetailNetRep(rec, fm)
    if net ~= 0 and faction.id then
        out[1] = { name = faction.name or S.FactionName(faction.id) or ("Faction " .. faction.id), amount = net }
    end
    for _, loss in ipairs(losses) do
        if loss.id ~= faction.id then
            out[#out + 1] = { name = loss.name or S.FactionName(loss.id) or ("Faction " .. loss.id), amount = -(loss.amount or 0) }
        end
    end
    return out
end

local function Giver(rec)
    if rec.inProgress and rec.finisher and rec.finisher.name then
        local f = rec.finisher
        return T.finish, R.UI.Style.NpcText(f)
    end
    local giver = rec.giver
    if giver and giver.name then return T.start, R.UI.Style.NpcText(giver) end
    local item = rec.startItem
    if item and (item.have or 0) > 0 then return T.start, "Use " .. tostring(item.name) .. " from your bags." end
    if item then return T.start end
end

local function DropText(rec)
    local d = not rec.inProgress and rec.startItem and rec.dropFrom
    if not (d and d.name) then return nil end
    if d.place then return "Drops in " .. d.place end
    local text = (d.object and "Contained in " or "Dropped by ") .. R.UI.Style.NpcText(d)
    local n = tonumber(d.others) or 0
    if n < 1 then return text end
    return text .. " and " .. n .. (n == 1 and " other" or " others")
end

local function NotesText(rec)
    local lines = {}
    local hint = rec.hint and rec.hint.text
    if hint and hint ~= "" then lines[#lines + 1] = hint end
    lines[#lines + 1] = DropText(rec)
    if lines[1] then return table.concat(lines, "\n") end
end

local function Columns(width)
    local full = { x = 0, y = 0, width = width }
    if width < MIN_TWO_COLUMNS then
        local one = { x = 0, y = 0, width = width }
        return { full = full, left = one, right = one }
    end
    local w = (width - COLUMN_GAP) / 2
    return { full = full, left = { x = 0, y = 0, width = w }, right = { x = w + COLUMN_GAP, y = 0, width = w } }
end

function R.UI.DetailBody(page, handlers)
    local area = page.scroll
    local function ReqLine(parent) return NewReqLine(parent, handlers) end

    local function AddSection(state, column, title, kind, text)
        local s = area:Acquire(kind or "section", NewSection)
        s:SetTitle(title)
        s:SetContentWidth(state.cols[column].width)
        if text then s:SetText(text) end
        state.sections[#state.sections + 1] = { titleText = title, section = s, text = text, column = column }
        return s
    end

    local function Finish(state, column, s)
        local col = state.cols[column]
        if col.used then col.y = col.y + SECTION_GAP end
        col.used = true
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", area.content, "TOPLEFT", col.x, -col.y)
        col.y = col.y + s:Layout()
    end

    local function Lines(state, column, title, list, pool, factory, fill)
        if not list[1] then return end
        local s = AddSection(state, column, title)
        local body = s:Body()
        local texts, y = {}, 0
        for i, data in ipairs(list) do
            local line = area:Acquire(pool, factory)
            line:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
            texts[i] = fill(line, data, state.cols[column].width)
            y = y + math.max(LINE_HEIGHT, line:GetHeight())
        end
        s:SetBodyHeight(y)
        state.sections[#state.sections].text = table.concat(texts, "\n")
        Finish(state, column, s)
    end

    local function FillReq(line, req, width)
        line:SetLineWidth(width)
        local outside = OUTSIDE_ICONS[req.outside]
        line:SetEndRoom(outside and (OUTSIDE_ICON + OUTSIDE_GAP) or 0)
        line:Set(req.text or "", req.met)
        line.req = req
        line.outsideIcon:SetShown(outside ~= nil)
        if outside then line.outsideIcon:SetState(outside) end
        line:EnableMouse(MapTarget(line) ~= nil)
        page.reqLines[#page.reqLines + 1] = line
        return req.text or ""
    end

    local function FillRep(line, data, width)
        line:SetWidth(width)
        line:Set(data.name, data.amount)
        page.repLines[#page.repLines + 1] = line
        return data.name .. " " .. R.UI.RepText(data.amount)
    end

    local function Items(state, column, title, items, opts)
        if not items[1] then return end
        local s = AddSection(state, column, title)
        local body = s:Body()
        local texts = {}
        for i, it in ipairs(items) do
            local entry = area:Acquire("item", R.UI.ItemEntry)
            entry:SetPoint("TOPLEFT", body, "TOPLEFT", ITEM_X, ITEM_Y - (i - 1) * (ITEM_HEIGHT + ITEM_GAP))
            texts[i] = entry:Set(it, opts)
            page.items[#page.items + 1] = entry
        end
        s:SetBodyHeight(-ITEM_Y + #items * ITEM_HEIGHT + (#items - 1) * ITEM_GAP)
        state.sections[#state.sections].text = table.concat(texts, "\n")
        Finish(state, column, s)
    end

    local function StartColumns(cols)
        local full = cols.full
        local top = full.y + (full.used and SECTION_GAP or 0)
        cols.left.y, cols.right.y = top, top
    end

    function page:LayoutBody()
        local rec = self.rec
        area:ReleaseAll()
        self.reqLines, self.items, self.sections, self.repLines = {}, {}, {}, {}
        local cols = Columns(area:ContentWidth())
        local state = { cols = cols, sections = self.sections }
        if rec.objective and rec.objective ~= "" then Finish(state, "full", AddSection(state, "full", T.objective, nil, rec.objective)) end
        StartColumns(cols)
        local title, text = Giver(rec)
        if text then
            Finish(state, "left", AddSection(state, "left", title, nil, text))
        elseif title then
            Items(state, "left", title, { rec.startItem }, { count = false })
        end
        Items(state, "left", T.items, rec.items or {})
        local notes = NotesText(rec)
        if notes then Finish(state, "left", AddSection(state, "left", T.notes, "notes", notes)) end
        Lines(state, "right", T.requirements, rec.requirements or {}, "req", ReqLine, FillReq)
        Lines(state, "right", T.reputation, R.UI.DetailRepLines(rec, self.fm) or {}, "rep", NewRepLine, FillRep)
        area:SetContentHeight(math.max(cols.full.y, cols.left.y, cols.right.y))
    end

    function page:ClearBody()
        area:ReleaseAll()
        self.reqLines, self.items, self.sections, self.repLines = {}, {}, {}, {}
    end
end
