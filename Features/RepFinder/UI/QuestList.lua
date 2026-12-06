local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local Lay = R.UI.Layout
local WIDTH = 330
local LIST_TOP, ROW_WIDTH = 26, 322
local STEP_INDENT, LIST_BOTTOM = 30, 4
local EMPTY_HEIGHT = 20
local ICON, ICON_Y, ICON_GAP = Lay.STATUS_ICON, -4, 3
local MARK_W = 52

local function MarkState(fm)
    local targets, unlocated = R.MarkTargets(fm)
    local n = #targets
    if not R.HasTomTom() then return false, "Install TomTom for waypoints.", n end
    if n == 0 and unlocated > 0 then return false, "No map location known.", 0 end
    if n == 0 then return false, "No quests to pick up now.", 0 end
    local open = #R.Unmarked(targets)
    if open == 0 then return false, "Every NPC is already marked.", 0 end
    return true, R.UI.Plural(open, "1 NPC to mark", "%d NPCs to mark"), open
end

local function MarkTip(fm)
    local active, line = MarkState(fm)
    local lines = { { left = "Mark all on the map", gold = true }, { left = line, grey = true } }
    if active and InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
    return lines
end

local function PaintPin(pin)
    UI.Textures.ApplyOrDot(pin, "mapPin", ICON)
end

local function CentreMark(b)
    local slot = UI.TextWidth(b.measure)
    local group = b.pin:GetWidth() + ICON_GAP + slot
    b.pin:ClearAllPoints()
    b.pin:SetPoint("LEFT", b, "LEFT", (MARK_W - group) / 2, 0)
end

local function MarkControl(left, page, handlers)
    local S = R.UI.Style
    local b = S.Button(left, { width = MARK_W, template = "UIMenuButtonStretchTemplate",
        tooltip = function() return page.fm and MarkTip(page.fm) end,
        onClick = function()
            local fm = page.fm
            if fm and MarkState(fm) and handlers.onMarkAll then handlers.onMarkAll(fm) end
        end })
    local face = S.ButtonFace(b, function() PaintPin(b.pin); CentreMark(b) end)
    b.pin = face:CreateTexture(nil, "OVERLAY")
    PaintPin(b.pin)
    b.count = S.Text(face, "small")
    b.count:SetJustifyH("LEFT")
    b.count:SetPoint("LEFT", b.pin, "RIGHT", ICON_GAP, 0)
    b.measure = S.Text(face, "small")
    b.measure:SetText("00")
    b.measure:Hide()
    return b
end

local function QuestCount(left, page)
    local S = R.UI.Style
    page.countIcon = left:CreateTexture(nil, "ARTWORK")
    page.countIcon:SetPoint("TOPLEFT", left, "TOPLEFT", Lay.LABEL_X, ICON_Y)
    page.countIcon:SetSize(R.UI.MarkDone(page.countIcon, ICON))
    page.count = S.Text(left, "small")
    page.count:SetPoint("LEFT", page.countIcon, "RIGHT", ICON_GAP, 0)
    page.countHit = CreateFrame("Frame", nil, left)
    page.countHit:SetPoint("TOPLEFT", page.countIcon, "TOPLEFT")
    page.countHit:SetPoint("BOTTOMRIGHT", page.count, "BOTTOMRIGHT")
    page.countHit:EnableMouse(true)
    page.countHit:SetScript("OnEnter", function(self)
        local fm = page.fm
        if fm and not fm.questsUnavailable then
            UI.ShowTooltip(self, ("%d of %d quests completed"):format(fm.done or 0, fm.total or 0))
        end
    end)
    page.countHit:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function Pane(page, handlers)
    local S = R.UI.Style
    local left = CreateFrame("Frame", nil, page)
    page.left = left
    left:SetWidth(WIDTH)
    left:SetPoint("TOPLEFT", page, "TOPLEFT", Lay.PAD, -Lay.CONTENT_TOP)
    left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", Lay.PAD, Lay.BOTTOM)
    QuestCount(left, page)
    page.markAll = MarkControl(left, page, handlers)
    page.markAll:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, 0)
    page.list = UI.ScrollArea(left)
    page.list:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -LIST_TOP)
    page.list:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
    page.empty = S.Text(page.list.content, "small", "grey")
    page.empty:SetWordWrap(false)
    page.empty:Hide()
end

function R.UI.QuestList(page, handlers)
    handlers = handlers or {}
    Pane(page, handlers)
    local area = page.list
    local rowHandlers = { onSelect = handlers.onSelect, onChain = handlers.onChain }
    local stepHandlers = { onSelect = handlers.onSelectStep }
    local function NewRow(parent) return R.UI.QuestRow(parent, rowHandlers) end
    local function NewStep(parent) return R.UI.StepRow(parent, stepHandlers) end
    local function NewHeader(parent) return R.UI.ZoneHeader(parent, handlers.onCollapse) end
    local function NewAlso(parent) return R.UI.AlsoLabel(parent) end

    local function ListWidth()
        local w = area:ContentWidth()
        return w > 0 and w or ROW_WIDTH
    end

    local function Place(state, frame, x, height, tag)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", area.content, "TOPLEFT", x, -state.y)
        state.y = state.y + height
        state.order[#state.order + 1] = tag
    end

    local function AddSteps(state, rec, steps, numbered, fm, view)
        for i, step in ipairs(steps) do
            local sr = area:Acquire("step", NewStep)
            sr:SetRowWidth(state.width - STEP_INDENT)
            sr:Update(step, numbered and i or nil, fm, view, rec.id)
            page.steps[#page.steps + 1] = sr
            Place(state, sr, STEP_INDENT, sr:GetHeight(), "step:" .. rec.id .. ":" .. step.id)
        end
    end

    local function AddRows(state, recs, fm, view)
        for _, rec in ipairs(recs) do
            local row = area:Acquire("row", NewRow)
            row:SetRowWidth(state.width)
            row:Update(rec, fm, view)
            page.rows[#page.rows + 1] = row
            Place(state, row, 0, row:GetHeight(), "row:" .. rec.id)
            local entry = rec.entry
            if view.expanded and view.expanded[entry and entry.key or rec.id] then
                AddSteps(state, rec, entry and entry.chain or rec.chain or {}, true, fm, view)
                local also = entry and entry.also or {}
                if #also > 0 then
                    local label = area:Acquire("also", NewAlso)
                    label:SetRowWidth(state.width - STEP_INDENT)
                    page.alsoLabels[#page.alsoLabels + 1] = label
                    Place(state, label, STEP_INDENT, label:GetHeight(), "also:" .. rec.id)
                    AddSteps(state, rec, also, false, fm, view)
                end
            end
        end
    end

    local function AddSection(state, key, name, count, recs, fm, view, tag)
        if #recs == 0 then return end
        if state.y > 0 then state.y = state.y + Lay.GROUP_GAP end
        local closed = R.IsCollapsed(key)
        local h = area:Acquire("header", NewHeader)
        h:SetWidth(state.width)
        h:Set(key, name, count, closed)
        page.headers[#page.headers + 1] = h
        Place(state, h, 0, h:GetHeight() + (closed and 0 or Lay.ROW_GAP), tag)
        if not closed then AddRows(state, recs, fm, view) end
    end

    function page:BuildList(fm, view)
        area:ReleaseAll()
        self.rows, self.steps, self.headers, self.alsoLabels = {}, {}, {}, {}
        local state = { y = 0, order = {}, width = ListWidth() }
        local groups = fm.groups or {}
        local zones, repeatable, later = groups.zones or {}, groups.repeatable or {}, groups.later or {}
        local inList = #zones == 0 and (#repeatable > 0 or #later > 0)
        self.empty:SetShown(inList)
        if inList then
            self.empty:SetText(R.UI.Style.EmptyText(groups))
            self.empty:SetWidth(state.width - Lay.LABEL_X)
            Place(state, self.empty, Lay.LABEL_X, EMPTY_HEIGHT, "empty")
        end
        for _, zone in ipairs(zones) do
            AddSection(state, "zone:" .. tostring(zone.name), zone.name, nil, zone.quests or {}, fm, view, "zone:" .. tostring(zone.name))
        end
        AddSection(state, "repeatable", "Repeatable", #repeatable, repeatable, fm, view, "group:repeatable")
        AddSection(state, "later", "Not available yet", #later, later, fm, view, "group:later")
        self.order = state.order
        area:SetContentHeight(state.y + LIST_BOTTOM)
    end

    function page:UpdateListHead(fm)
        self.count:SetText(fm.questsUnavailable and "" or ((fm.done or 0) .. "/" .. (fm.total or 0)))
        self.countIcon:SetShown(not fm.questsUnavailable)
        local active, _, n = MarkState(fm)
        local mark = self.markAll
        mark.count:SetText(tostring(n))
        mark:SetActive(active)
        CentreMark(mark)
    end

    function page:Header(key)
        for _, h in ipairs(self.headers or {}) do
            if h.key == key then return h end
        end
    end

    local function Rebuild()
        if page.fm and page.shownView then
            local offset = area:GetScroll()
            page:BuildList(page.fm, page.shownView)
            area:SetScroll(offset)
        end
    end
    area:HookScript("OnSizeChanged", Rebuild)
    UI.OnLooksChanged(function()
        if page.left:IsVisible() then Rebuild() end
    end)
end
