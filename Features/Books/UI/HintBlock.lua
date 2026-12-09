local _, ns = ...
local UI = ns.UI

ns.Books = ns.Books or {}
local B = ns.Books
B.UI = B.UI or {}

local PAD, LINE_GAP = 8, 6

local function Known(place)
    return place ~= nil and B.MapKnown(place.mapID)
end

function B.UI.Openable(book, state)
    if book.hint and book.hint ~= "" then return true end
    if book.notLive then return false end
    if book.path or state == "inBags" or state == "inLog" then return true end
    for _, spot in ipairs(book.spots or {}) do
        if spot.maybe then return true end
    end
    return false
end

function B.UI.HintItems(book, state)
    local items = {}
    if book.hint and book.hint ~= "" then items[#items + 1] = { text = book.hint } end
    if book.notLive then return items end
    local path = book.path
    if path then
        local zone = B.UI.ZoneName(path.mapID)
        items[#items + 1] = { line = path.name, place = Known(path) and path or nil,
            title = book.name .. " (" .. path.name .. ")", detail = zone and (path.name .. " (" .. zone .. ")") or path.name }
    end
    if state == "inBags" then
        items[#items + 1] = { text = "Use it from your bags." }
    elseif state == "inLog" then
        local text, point = B.HandIn(book.quest)
        items[#items + 1] = { text = point and ("Hand it in at " .. point.title .. ".") or text }
    end
    for _, spot in ipairs(book.spots or {}) do
        if spot.maybe then
            local zone = B.UI.ZoneName(spot.mapID)
            items[#items + 1] = { line = zone and ("Also reported at " .. zone .. ".") or "Also reported at another spot.", place = Known(spot) and spot or nil,
                title = book.name .. " (reported)", detail = B.UI.Titled(book, spot) }
        end
    end
    return items
end

local function NewLine(block, handlers)
    local Lay = UI.Layout
    local line = UI.RequirementLine(block, { icon = "mapPin", iconSize = Lay.SMALL_ICON, gap = LINE_GAP, wrap = true })
    line:SetScript("OnMouseUp", function(self, button)
        if button ~= "LeftButton" or not self.item.place then return end
        local p = self.item.place
        handlers.onPlace({ mapID = p.mapID, x = p.x, y = p.y }, self.item.title)
    end)
    line:SetScript("OnEnter", function(self)
        if not self.item.place then return end
        local lines = { { left = "Mark on the map", gold = true }, { left = self.item.detail, grey = true } }
        if InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
        UI.ShowLinesTooltip(self, lines)
    end)
    line:SetScript("OnLeave", function() UI.HideTooltip() end)
    return line
end

function B.UI.HintBlock(parent, handlers)
    local P = UI.Palette
    local block = CreateFrame("Frame", nil, parent)
    block.bg = UI.PanelFill(block, "BACKGROUND", { P.raise[1], P.raise[2], P.raise[3], UI.TILE_ALPHA })
    block.bg:SetAllPoints(block)
    block.texts, block.lines = {}, {}
    block.title = UI.Style.Text(block, "body", "gold")
    block.title:SetWordWrap(true)
    block.title:SetJustifyH("LEFT")

    local function Text(i)
        local fs = block.texts[i]
        if not fs then
            fs = UI.Style.Text(block, "small", "white")
            fs:SetWordWrap(true)
            fs:SetJustifyH("LEFT")
            block.texts[i] = fs
        end
        return fs
    end

    local function Line(i)
        local line = block.lines[i]
        if not line then
            line = NewLine(block, handlers)
            block.lines[i] = line
        end
        return line
    end

    function block:Update(items, width, title)
        local Lay = UI.Layout
        self:SetWidth(width)
        local inner = width - 2 * PAD
        local y, nText, nLine = PAD, 0, 0
        self.title:SetWidth(inner)
        self.title:SetText(title or "")
        self.title:ClearAllPoints()
        self.title:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -y)
        self.title:SetShown(title ~= nil)
        if title then y = y + self.title:GetStringHeight() end
        for i, item in ipairs(items) do
            if i > 1 or title then y = y + Lay.ROW_GAP end
            local region, h
            if item.line then
                nLine = nLine + 1
                region = Line(nLine)
                region.item = item
                region:SetLineWidth(inner)
                region:Set(item.line, true)
                region:EnableMouse(item.place ~= nil)
                h = region.height
            else
                nText = nText + 1
                region = Text(nText)
                region:SetWidth(inner)
                region:SetText(item.text)
                h = region:GetStringHeight()
            end
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -y)
            region:Show()
            y = y + h
        end
        for i = nText + 1, #self.texts do self.texts[i]:Hide() end
        for i = nLine + 1, #self.lines do self.lines[i]:Hide() end
        self:SetHeight(y + PAD)
        return y + PAD
    end

    return block
end
