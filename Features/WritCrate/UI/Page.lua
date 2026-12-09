local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage
local P = ns.WritPlanner

local KEY = "WritCratePlanner"
local TICK = 0.5
local PICK_HINT = "Pick an option to see its plan."

function WP.Count()
    local market = P.MarketResult()
    for _, which in ipairs({ "rep", "favor" }) do
        local m = market and market[which]
        if m and m.tier and type(m.pct) == "number" then return ("%+d%%"):format(math.floor(m.pct * 100 + 0.5)) end
    end
end

local function HeaderCount(e)
    local parts = { tostring(e.count or 0) }
    if e.right then parts[#parts + 1] = e.right end
    if e.extra then parts[#parts + 1] = e.extra end
    return table.concat(parts, UI.Style.SEP)
end

local function PlanLines(r)
    if not (P.Planned(r) and r.options and #r.options > 0) or r.progress then return nil end
    local o = r.selected and r.options[r.selected]
    if not o then return { { left = PICK_HINT, grey = true } } end
    local lines = P.PlanLines(r, o, P.OptionLabel(r, r.selected))
    table.remove(lines, 1)
    return lines
end

local function Rows(page, options, groups)
    local list, Lay = page.list, UI.Layout
    list:ReleaseAll()
    page.options, page.lines, page.headers = {}, {}, {}
    list.content.optionRows, list.content.lineRows, list.content.headerRows = page.options, page.lines, page.headers
    local optionW, optionX = WP.UI.Columns(options)
    local body = {}
    for _, e in ipairs(groups) do
        if not e.header then body[#body + 1] = e end
    end
    local lineW, lineX = WP.UI.Columns(body)
    local width, y = list:ContentWidth(), 0
    local function Place(row, h, gap)
        if y > 0 then y = y + gap end
        row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -y)
        y = y + h
    end
    for _, e in ipairs(options) do
        local row = list:Acquire("option", page.newOption)
        row:SetColumns(optionW, optionX)
        row:Set(e)
        page.options[#page.options + 1] = row
        Place(row, row:GetHeight(), Lay.ROW_GAP)
    end
    for _, e in ipairs(groups) do
        if e.header then
            local row = list:Acquire("header", page.newHeader)
            row:SetWidth(width)
            row:Set(e.data.group, e.title or e.text, HeaderCount(e), e.closed)
            page.headers[#page.headers + 1] = row
            Place(row, Lay.HEADER_H, Lay.GROUP_GAP)
        else
            local row = list:Acquire("line", page.newLine)
            row:SetColumns(lineW, lineX)
            page.lines[#page.lines + 1] = row
            local h = row:Set(e)
            Place(row, h, Lay.ROW_GAP)
        end
    end
    list:SetContentHeight(y + Lay.BOTTOM)
end

local function SyncLink(page)
    local id = ns.WritState.Standing().factionID
    local linked = id ~= nil and ns.Hub.HasSection("reputation")
    page.statusFaction = linked and id or nil
    page.controls:SetLink(linked, linked and ns.Reputation.FactionName(id) or nil)
end

local function Draw(page, r, ds)
    local picked = ds.picked
    page.controls:Update(ds)
    SyncLink(page)
    if page.picked ~= r.selected then
        page.picked = r.selected
        page.list:ScrollToTop()
    end
    local rows = ds.rows or {}
    if picked then Rows(page, ds.options, rows) else Rows(page, rows, {}) end
    page.side:Update(ds, PlanLines(r))
end

local function Build(host, width, height)
    local Lay, WL = UI.Layout, WP.UI.Layout
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.options, page.lines, page.headers = {}, {}, {}
    page.body = CreateFrame("Frame", nil, page)
    page.body:SetAllPoints(page)
    local body = page.body

    local handlers = {
        onMode = function(mode) P.SetMode(mode) end,
        onSearch = function() P.SearchClick() end,
        onSubmit = function() P.Search() end,
        onSettings = function() ns.OpenFeatureOptions(KEY) end,
        clean = function(text) return P.CleanAmount(text) end,
        standingItems = function() return P.StandingItems() end,
        onStatus = function()
            if page.statusFaction then ns.Hub.Open("reputation", { faction = page.statusFaction }) end
        end,
    }
    page.controls = WP.UI.Controls(body, width - 2 * Lay.PAD, handlers)
    page.controls:SetPoint("TOPLEFT", page, "TOPLEFT", Lay.PAD, -Lay.PAD)
    page.rule = body:CreateTexture(nil, "ARTWORK")
    page.rule:SetHeight(1)
    page.rule:SetPoint("TOPLEFT", page.controls, "BOTTOMLEFT", 0, -Lay.ROW_GAP)
    page.rule:SetPoint("TOPRIGHT", page.controls, "BOTTOMRIGHT", 0, -Lay.ROW_GAP)
    UI.PaintRule(page.rule)
    UI.OnLooksChanged(function() UI.PaintRule(page.rule) end)

    page.left = CreateFrame("Frame", nil, body)
    page.left:SetWidth(WL.COLUMN_W)
    page.left:SetPoint("TOPLEFT", page.rule, "BOTTOMLEFT", 0, -Lay.ROW_GAP)
    page.left:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", Lay.PAD, Lay.BOTTOM)
    page.list = UI.ScrollArea(page.left)
    page.list:SetWidth(WL.COLUMN_W)
    local contentW = page.list:ContentWidth()
    page.newOption = function(parent) return WP.UI.OptionRow(parent, contentW, function(data) P.Pick(data) end) end
    page.newLine = function(parent) return WP.UI.LineRow(parent, contentW) end
    page.newHeader = function(parent) return UI.ZoneHeader(parent, function(key) P.Pick({ group = key }) end) end

    page.list:SetPoint("TOPLEFT", page.left, "TOPLEFT", 0, 0)
    page.list:SetPoint("BOTTOMLEFT", page.left, "BOTTOMLEFT", 0, 0)

    local sideH = height - (Lay.PAD + page.controls:GetHeight() + Lay.ROW_GAP + 1 + Lay.ROW_GAP)
    page.side = WP.UI.PlanPane(body, WL.COLUMN_W, sideH, {
        onReset = function() P.Reset() end,
        onCreate = function() P.CreateList(false) end,
    })
    page.side:SetPoint("TOPRIGHT", page.rule, "BOTTOMRIGHT", 0, -Lay.ROW_GAP)

    page.empty = UI.EmptyState(page)
    page.empty:SetPoint("CENTER", page, "CENTER", 0, 0)

    local view = {
        Ready = function() return true end,
        IsShown = function() return page.visible == true end,
        TargetText = function() return page.controls.box:GetText() end,
        SetTargetText = function(text) page.controls.box:SetText(text) end,
        Draw = function(r, ds) Draw(page, r, ds) end,
    }
    P.SetView(view)
    P.InitView()

    local since = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        since = since + (elapsed or 0)
        if since < TICK then return end
        since = 0
        P.Tick()
    end)
    page:SetScript("OnShow", function()
        page.visible = true
        P.SyncAHButton()
    end)
    page:SetScript("OnHide", function()
        page.visible, page.opened = false, false
        page.controls.box:ClearFocus()
        P.StopAll()
        P.SyncAHButton()
    end)
    return page
end

function WP.CreatePage(host, width, height)
    return Build(host, width, height)
end

function WP.Show(page, _)
    local usable, reason = P.Usable()
    page.body:SetShown(usable)
    page.empty:SetShown(not usable)
    if not usable then
        page.empty:Set({ heading = reason })
        return
    end
    local last = P.LastResult()
    if page.opened and last then
        P.Show(last)
        return
    end
    page.opened = true
    P.Open()
end

WP.HubSection = {
    id = "writs", group = "tools", order = 10, title = "Writs",
    build = function(host, width, height) return WP.CreatePage(host, width, height) end,
    show = function(page, target) WP.Show(page, target) end,
    count = WP.Count,
}
