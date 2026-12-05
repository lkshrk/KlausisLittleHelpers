local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local LEFT, WIDTH, BOTTOM = 14, 330, 10
local LIST_TOP, ROW_WIDTH = 26, 322
local SECTION_GAP, STEP_INDENT, LIST_BOTTOM = 4, 34, 4
local EMPTY_HEIGHT, EMPTY_PAD = 20, 8

local function RouteAllTip(n)
    if n == 0 then return "Nothing to pick up right now" end
    if n == 1 then return "Route to the 1 quest you can pick up" end
    return ("Route to all %d quests you can pick up"):format(n)
end

local function Pane(page, handlers)
    local S = R.UI.Style
    local left = CreateFrame("Frame", nil, page)
    page.left = left
    left:SetWidth(WIDTH)
    left:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, -R.UI.Layout.CONTENT_TOP)
    left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", LEFT, BOTTOM)
    page.heading = S.Text(left, "section-title")
    page.heading:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -2)
    page.heading:SetText("Quests")
    page.count = S.Text(left, "body")
    page.count:SetPoint("TOPLEFT", left, "TOPLEFT", 62, -5)
    page.routeAll = S.Button(left, { text = "Route all", width = 84,
        tooltip = function() return page.fm and RouteAllTip(page.routeAllCount or 0) end,
        onClick = function()
            local fm = page.fm
            if fm and (page.routeAllCount or 0) > 0 and handlers.onRouteAll then handlers.onRouteAll(fm) end
        end })
    page.routeAll:SetPoint("TOPRIGHT", left, "TOPRIGHT", 0, 0)
    page.list = UI.ScrollArea(left)
    page.list:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -LIST_TOP)
    page.list:SetPoint("BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0)
    page.empty = S.Font(page.list.content, "GameFontHighlight", "grey")
    page.empty:Hide()
end

function R.UI.QuestList(page, handlers)
    handlers = handlers or {}
    Pane(page, handlers)
    local area = page.list
    local rowHandlers = { onSelect = handlers.onSelect, onChain = handlers.onChain }
    local function NewRow(parent) return R.UI.QuestRow(parent, rowHandlers) end
    local function NewStep(parent) return R.UI.StepRow(parent, rowHandlers) end
    local function NewHeader(parent) return R.UI.ZoneHeader(parent, handlers.onCollapse) end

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

    local function AddRows(state, recs, fm, view)
        for _, rec in ipairs(recs) do
            local row = area:Acquire("row", NewRow)
            row:SetRowWidth(state.width)
            row:Update(rec, fm, view)
            page.rows[#page.rows + 1] = row
            Place(state, row, 0, row:GetHeight(), "row:" .. rec.id)
            if view.expanded and view.expanded[rec.id] then
                for i, step in ipairs(rec.chain or {}) do
                    local sr = area:Acquire("step", NewStep)
                    sr:SetRowWidth(state.width - STEP_INDENT)
                    sr:Update(step, i, fm, view)
                    page.steps[#page.steps + 1] = sr
                    Place(state, sr, STEP_INDENT, sr:GetHeight(), "step:" .. rec.id .. ":" .. step.id)
                end
            end
        end
    end

    local function AddSection(state, key, name, count, recs, fm, view, tag)
        if #recs == 0 then return end
        if state.y > 0 then state.y = state.y + SECTION_GAP end
        local closed = R.IsCollapsed(key)
        local h = area:Acquire("header", NewHeader)
        h:SetWidth(state.width)
        h:Set(key, name, count, closed)
        page.headers[#page.headers + 1] = h
        Place(state, h, 0, h:GetHeight(), tag)
        if not closed then AddRows(state, recs, fm, view) end
    end

    function page:BuildList(fm, view)
        area:ReleaseAll()
        self.rows, self.steps, self.headers = {}, {}, {}
        local state = { y = 0, order = {}, width = ListWidth() }
        local groups = fm.groups or {}
        local zones, repeatable, later = groups.zones or {}, groups.repeatable or {}, groups.later or {}
        self.empty:SetShown(#zones == 0)
        if #zones == 0 then
            local text = fm.questsUnavailable or R.UI.Style.EmptyText(groups)
            self.empty:SetText(fm.upcoming and (text .. "\n" .. fm.upcoming) or text)
            self.empty:SetWidth(state.width)
            Place(state, self.empty, 4, math.max(EMPTY_HEIGHT, self.empty:GetStringHeight() + EMPTY_PAD), "empty")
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
        self.count:SetText(fm.questsUnavailable and "" or ((fm.done or 0) .. " / " .. (fm.total or 0) .. " done"))
        self.routeAllCount = #R.RouteAllStops(fm)
        self.routeAll:SetActive(self.routeAllCount > 0)
    end

    function page:Header(key)
        for _, h in ipairs(self.headers or {}) do
            if h.key == key then return h end
        end
    end

    area:HookScript("OnSizeChanged", function()
        if page.fm and page.shownView then
            local offset = area:GetScroll()
            page:BuildList(page.fm, page.shownView)
            area:SetScroll(offset)
        end
    end)
end
