local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local ROW_H, ICON_X, TEXT_X, TITLE_TOP, SUB_TOP, LINE1_Y = 36, 6, 26, -4, -20, -10
local PIN, PIN_RIGHT, TITLE_GAP = 16, -6, 6
local NOT_LIVE = "Not in WoW Forever yet."

function B.UI.ZoneName(mapID)
    local zone = ns.Data.Books.zones[mapID]
    return zone and zone.name or nil
end

function B.UI.Titled(book, point, title)
    if not point then return title end
    local function Different(place)
        return place and place.mapID ~= point.mapID and B.MapKnown(place.mapID)
    end
    local acrossMaps = Different(book.path)
    for _, spot in ipairs(book.spots or {}) do
        if Different(spot) then acrossMaps = true; break end
    end
    local zone = acrossMaps and B.UI.ZoneName(point.mapID)
    return zone and (title .. " (" .. zone .. ")") or title
end

function B.UI.Points(book)
    local primary
    for _, spot in ipairs(book.spots or {}) do
        if not spot.maybe and B.MapKnown(spot.mapID) then
            primary = { mapID = spot.mapID, x = spot.x, y = spot.y, title = book.name }
            break
        end
    end
    local path = book.path
    if not primary and path and B.MapKnown(path.mapID) then
        primary = { mapID = path.mapID, x = path.x, y = path.y, title = book.name .. " (" .. path.name .. ")" }
    end
    local all = ns.BooksLogic.MarkTargets({ book }, { [book.quest] = "missing" }, B.MapKnown)
    local others = {}
    for _, t in ipairs(all) do
        if not primary then
            primary = t
        elseif not (t.mapID == primary.mapID and t.x == primary.x and t.y == primary.y) then
            others[#others + 1] = t
        end
    end
    return primary, others
end

function B.UI.StateIcon(state)
    if state == "missing" then return "loreBook" end
    if state == "inBags" or state == "inLog" then return "questActive" end
    if state == "done" then return "done" end
    return nil
end

local function SubText(book)
    if book.notLive then return NOT_LIVE end
    local spot = book.spots and book.spots[1]
    local zone = spot and B.UI.ZoneName(spot.mapID) or ""
    if not book.hint or book.hint == "" then return zone end
    if zone == "" then return book.hint end
    return zone .. UI.Style.SEP .. book.hint
end

local function PinTip(row)
    local book = row.book
    if not book then return nil end
    local extra
    if row.others and #row.others > 0 and ns.Waypoints.Can("marks") then
        extra = UI.Plural(#row.others, "Also marks 1 other location.", "Also marks %d other locations.")
    end
    local title = row.point and row.point.title or book.name
    return UI.PinTooltip(B.UI.Titled(book, row.point, title), row.point, nil, nil, extra)
end

local function PaintIcon(row)
    local Lay = UI.Layout
    local name = B.UI.StateIcon(row.state)
    row.icon:SetShown(name ~= nil)
    row.icon.iconName = name
    if name == "done" then
        row.icon:SetSize(UI.Textures.ApplyDone(row.icon, Lay.STATUS_ICON))
    elseif name then
        UI.Textures.ApplyOrDot(row.icon, name, Lay.STATUS_ICON)
    end
end

local function Build(row, handlers)
    local S = UI.Style
    row.content = CreateFrame("Frame", nil, row)
    row.content:SetAllPoints(row)
    row.icon = row.content:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER", row, "TOPLEFT", ICON_X + UI.Layout.STATUS_ICON / 2, LINE1_Y)
    row.title = S.Text(row.content, "body", "white")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, TITLE_TOP)
    row.title:SetWordWrap(false)
    row.title:SetJustifyH("LEFT")
    row.sub = S.Text(row.content, "small", "grey")
    row.sub:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X, SUB_TOP)
    row.sub:SetWordWrap(false)
    row.sub:SetJustifyH("LEFT")
    row.pin = UI.IconButton(row, { icon = "mapPin", size = PIN, iconSize = PIN, idleAlpha = UI.IDLE_ALPHA, dot = true,
        tooltip = function() return PinTip(row) end,
        onClick = function()
            if row.point then handlers.onPin(row.book, row.point, row.others) end
        end })
    row.pin:SetPoint("CENTER", row, "TOPRIGHT", PIN_RIGHT - PIN / 2, LINE1_Y)
    row.pin:HookScript("OnEnter", function() row.hover = true; row:Paint() end)
    row.pin:HookScript("OnLeave", function() row.hover = false; row:Paint() end)
end

local function Layout(row)
    local w = row.width
    local title = w - TEXT_X - (row.pin:IsShown() and (PIN - PIN_RIGHT + TITLE_GAP) or -PIN_RIGHT)
    row.title:SetWidth(math.max(1, title))
    row.sub:SetWidth(math.max(1, w - TEXT_X + PIN_RIGHT))
end

function B.UI.BookRow(parent, handlers)
    local row = CreateFrame("Button", nil, parent)
    row.width = 0
    row:SetHeight(ROW_H)
    row.hl = UI.HoverWash(row, { manual = true })
    function row:Paint()
        local lit = self.selected or self.hover
        self.hl:SetShown(lit and true or false)
        if not lit then return end
        if self.selected then
            local r, g, b = UI.Accent()
            self.hl:SetColorTexture(r, g, b, UI.SELECTED_ALPHA)
        else
            self.hl:SetColorTexture(1, 1, 1, UI.HOVER_ALPHA)
        end
    end
    Build(row, handlers)
    row:SetScript("OnEnter", function(self)
        self.hover = true
        self:Paint()
        if self.book and (UI.IsCut(self.title) or UI.IsCut(self.sub)) then
            UI.ShowLinesTooltip(self, { { left = self.title:GetText(), gold = true }, { left = self.sub:GetText() } })
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.hover = false
        self:Paint()
        UI.HideTooltip()
    end)
    row:SetScript("OnClick", function(self)
        if self.book and self.openable then handlers.onSelect(self.book) end
    end)
    UI.OnLooksChanged(function()
        if row.book then PaintIcon(row); row:Paint() end
    end)

    function row:SetRowWidth(w)
        self.width = w
        self:SetWidth(w)
        if self.book then Layout(self) end
    end

    function row:Update(book, state, opts)
        self.book, self.state = book, state
        self.openable = opts.openable and true or false
        self.selected = opts.selected and true or false
        self.title:SetText(book.name or "")
        self.sub:SetText(SubText(book))
        PaintIcon(self)
        self.content:SetAlpha((state == "done" or book.notLive) and UI.IDLE_ALPHA or 1)
        self.point, self.others = nil, nil
        if book.notLive then
            self.pin:Hide()
        else
            self.point, self.others = B.UI.Points(book)
            self.pin:Show()
            self.pin:SetActive(self.point ~= nil)
        end
        Layout(self)
        self:Paint()
    end

    return row
end
