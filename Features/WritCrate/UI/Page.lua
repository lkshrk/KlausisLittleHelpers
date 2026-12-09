local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage
local P = ns.WritPlanner

local TICK = 0.5
local PICK_HINT = "Pick an option to see its plan."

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
    local results = P.Planned(r) and r.options and #r.options > 0 and not r.progress
    page.controls:ClearAllPoints()
    if results or r.progress then
        page.controls:SetWidth(800 - 2 * UI.Layout.PAD)
        page.controls.status:SetWidth(800 - 2 * UI.Layout.PAD)
        page.controls:SetPoint("TOPLEFT", page, "TOPLEFT", UI.Layout.PAD, -UI.Layout.PAD)
    else
        page.controls:SetWidth(458)
        page.controls.status:SetWidth(458)
        page.controls:SetPoint("CENTER", page, "CENTER", 0, 0)
    end
    page.idleHint:SetShown(not results and not r.progress)
    page.rule:SetShown(results or r.progress)
    page.left:SetShown(results and true or false)
    page.side.reset:SetShown(results and true or false)
    page.side.create:SetShown(results and true or false)
    page.side:SetShown(results or r.progress)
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
        clean = function(text) return P.CleanAmount(text) end,
        standingItems = function() return P.StandingItems() end,
        onStatus = function()
            if page.statusFaction then ns.Hub.Open("reputation", { faction = page.statusFaction }) end
        end,
    }
    page.controls = WP.UI.Controls(body, width - 2 * Lay.PAD, handlers)
    page.idleHint = UI.Style.Text(body, "body", "grey")
    page.idleHint:SetPoint("TOPLEFT", page.controls, "BOTTOMLEFT", 0, -Lay.GROUP_GAP)
    page.idleHint:SetText("Type a target amount and search at the auction house.")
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
    page.left.fill = UI.PanelFill(page.left, "BACKGROUND", UI.Palette.raise, UI.TILE_ALPHA)
    page.left.fill:SetAllPoints(page.left)
    page.left.title = UI.Style.Text(page.left, "body", "gold")
    page.left.title:SetPoint("TOPLEFT", page.left, "TOPLEFT", Lay.LABEL_X, -6)
    page.left.title:SetText("Options")
    page.list = UI.ScrollArea(page.left)
    page.list:SetWidth(WL.COLUMN_W - Lay.LABEL_X)
    local contentW = page.list:ContentWidth()
    page.newOption = function(parent) return WP.UI.OptionRow(parent, contentW, function(data) P.Pick(data) end) end
    page.newLine = function(parent) return WP.UI.LineRow(parent, contentW) end
    page.newHeader = function(parent) return UI.ZoneHeader(parent, function(key) P.Pick({ group = key }) end) end

    page.list:SetPoint("TOPLEFT", page.left, "TOPLEFT", Lay.LABEL_X, -Lay.HEADER_H)
    page.list:SetPoint("BOTTOMLEFT", page.left, "BOTTOMLEFT", Lay.LABEL_X, 0)

    local sideH = height - (Lay.PAD + page.controls:GetHeight() + Lay.ROW_GAP + 1 + Lay.ROW_GAP + Lay.BOTTOM)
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
        if page.visible then return end
        page.visible = true
        P.SyncAHButton()
    end)
    page:SetScript("OnHide", function()
        if not page.visible then return end
        page.visible, page.opened = false, false
        if UI.IsMenuOpen(page.controls.target) then UI.CloseMenus() end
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

local window, page, attached
local auctionVisit = 0

function P.Window()
    return window
end

function P.OpenWindow(besideAH)
    local usable, reason = P.Usable()
    if not usable then ns.Print(reason); return end
    local host = besideAH and P.AuctionHost()
    local wantsAttached = host and host:IsShown()
    if InCombatLockdown() then
        local visit = auctionVisit
        UI.Defer("KLH_WritPlannerOpen", function()
            if not wantsAttached or visit == auctionVisit then P.OpenWindow(wantsAttached) end
        end)
        return
    end
    if not window then
        window = UI.Window({ name = "KLHWritCratePlannerWindow", title = "Writ & Crate Planner",
            width = 800, height = 496, titleHeight = 26, settingsKey = "WritCratePlanner" })
        page = WP.CreatePage(window.body, 800, 470)
        window:HookScript("OnShow", function()
            page:Show()
            page:GetScript("OnShow")(page)
            WP.Show(page)
        end)
        window:HookScript("OnHide", function()
            page:GetScript("OnHide")(page)
            page:Hide()
        end)
        page:Hide()
    end
    attached = wantsAttached and true or false
    if attached then
        window:ClearAllPoints()
        local left = host.GetLeft and host:GetLeft()
        local right = host.GetRight and host:GetRight()
        local screenW = UIParent:GetWidth()
        local scale = host.GetEffectiveScale and host:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1
        local rightRoom = right and screenW - right * scale
        local leftRoom = left and left * scale
        if rightRoom and rightRoom < window:GetWidth() + 4
            and leftRoom and leftRoom > rightRoom then
            window:SetPoint("TOPRIGHT", host, "TOPLEFT", -4, 0)
        else
            window:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
        end
    else
        window:RestorePosition()
    end
    if window:IsShown() then WP.Show(page) else window:Show() end
end

function P.ToggleWindow()
    if window and window:IsShown() then window:Hide() else P.OpenWindow(true) end
end

function P.CloseAttachedWindow()
    auctionVisit = auctionVisit + 1
    if attached and window then window:Hide() end
end
