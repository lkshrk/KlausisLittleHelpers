local _, ns = ...
local UI = ns.UI
local WP = ns.WritPage
local P = ns.WritPlanner

local TICK = 0.5
local PICK_HINT = "Pick an option to see its plan."

local function HeaderCount(e)
    local parts = { UI.FormatNumber(e.count or 0) }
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
    page.controls:SetWidth(800 - 2 * UI.Layout.PAD)
    page.controls.status:SetWidth(800 - 2 * UI.Layout.PAD)
    page.controls:SetPoint("TOPLEFT", page, "TOPLEFT", UI.Layout.PAD, -UI.Layout.PAD)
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
local beside, raised = false, false
local placed = setmetatable({}, { __mode = "v" })
local OVER_X, OVER_Y = 8, 40
local ABOVE = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN" }

local function Side(host, strict)
    local box = P.ScreenBox(host)
    local need = window:GetWidth() + 4
    local rightRoom = box.right and UIParent:GetWidth() - box.right
    local leftRoom = box.left
    if not rightRoom or rightRoom >= need then return "right" end
    if strict then return leftRoom and leftRoom >= need and "left" or nil end
    return leftRoom and leftRoom > rightRoom and "left" or "right"
end

local function Fits(host)
    local box = P.ScreenBox(host)
    if not (box.right and box.top) then return false end
    local right, top = box.right - OVER_X, box.top - OVER_Y
    return right <= UIParent:GetWidth() and right - window:GetWidth() >= 0
        and top <= UIParent:GetHeight() and top - window:GetHeight() >= 0
end

local function Place(host)
    local tsm = host ~= nil and host ~= P.AuctionHost()
    local side = host and Side(host, tsm)
    if host and not side and Fits(host) then side = "over" end
    placed.host = host
    attached = side ~= nil
    local strata = tsm and P.FrameRead(host, "GetFrameStrata")
    if type(strata) == "string" then
        raised = true
        window:SetFrameStrata(side == "over" and ABOVE[strata] or strata)
    elseif raised then
        raised = false
        window:SetFrameStrata("MEDIUM")
    end
    if side then window:ClearAllPoints() end
    if side == "left" then
        window:SetPoint("TOPRIGHT", host, "TOPLEFT", -4, 0)
    elseif side == "right" then
        window:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    elseif side == "over" then
        window:SetPoint("TOPRIGHT", host, "TOPRIGHT", -OVER_X, -OVER_Y)
    else
        window:RestorePosition()
    end
end

function P.SyncWindow()
    if not beside or not window or not window:IsShown() or InCombatLockdown() then return end
    local host = P.AttachHost()
    if host ~= placed.host then Place(host) end
end

function P.Window()
    return window
end

function P.OpenWindow(besideAH)
    local usable, reason = P.Usable()
    if not usable then ns.Print(reason); return end
    local host = besideAH and P.AttachHost() or nil
    local wantsAttached = besideAH and (host ~= nil or P.depth.ahOpen) and true or false
    if InCombatLockdown() then
        local visit = auctionVisit
        UI.Defer("KLH_WritPlannerOpen", function()
            if not wantsAttached or visit == auctionVisit then P.OpenWindow(wantsAttached) end
        end)
        return
    end
    if not window then
        window = UI.Window({ name = "KLHWritCratePlannerWindow", title = "Writ & Crate Planner",
            width = 800, height = 496, titleHeight = 26, settingsKey = "WritCratePlanner",
            onSettings = function() ns.OpenFeatureOptions("WritCratePlanner") end })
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
    beside = wantsAttached
    Place(host)
    if window:IsShown() then WP.Show(page) else window:Show() end
end

function P.ToggleWindow()
    if window and window:IsShown() then window:Hide() else P.OpenWindow(true) end
end

function P.CloseAttachedWindow()
    auctionVisit = auctionVisit + 1
    beside = false
    if attached and window then window:Hide() end
    if raised and window then
        raised = false
        window:SetFrameStrata("MEDIUM")
    end
end
