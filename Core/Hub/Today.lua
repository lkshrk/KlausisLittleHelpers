local _, ns = ...
local UI = ns.UI

local Today = {}
ns.HubToday = Today

local EMPTY = "Nothing ready right now."
local READY, RUNNING = "Ready now", "Running"

local function Valid(item)
    return type(item) == "table" and type(item.text) == "string"
end

function Today.Collect()
    local ready, running = {}, {}
    for _, e in ipairs(ns.Hub.Entries()) do
        if ns.IsRunning(e.key) and not ns.EnableFailed(e.key) then
            local good, lines = ns.Hub.Call(e.hub.today)
            if good and type(lines) == "table" then
                for _, line in ipairs(lines) do
                    if Valid(line) then ready[#ready + 1] = line end
                end
            end
            local ran, entry = ns.Hub.Call(e.hub.running)
            if ran and Valid(entry) then running[#running + 1] = entry end
        end
    end
    return ready, running
end

local function Retire(row)
    if GameTooltip:IsOwned(row) then UI.HideTooltip() end
end

local function NewRow(page, clickable)
    return function(parent)
        local row = CreateFrame("Button", nil, parent)
        page.rows[#page.rows + 1] = row
        row:SetHeight(UI.Layout.HEADER_H)
        row.label = UI.Style.Text(row, "body")
        row.label:SetWordWrap(false)
        row.label:SetPoint("LEFT", row, "LEFT", UI.Layout.LABEL_X, 0)
        if clickable then
            row.hl = UI.HoverWash(row, { manual = true })
            row.where = UI.Style.Text(row, "small", "grey")
            row.where:SetJustifyH("RIGHT")
            row.where:SetPoint("RIGHT", row, "RIGHT", -UI.Layout.LABEL_X, 0)
            row:SetScript("OnClick", function(self) ns.Hub.Open(self.id, self.item.target) end)
        end
        row:SetScript("OnEnter", function(self)
            if clickable then
                self.hl:Show()
                UI.ShowLinesTooltip(self, { { left = "Open " .. self.title, gold = true }, { left = self.item.text, grey = true } })
            elseif UI.IsCut(self.label) then
                UI.ShowTooltip(self, self.item.text)
            end
        end)
        row:SetScript("OnLeave", function(self)
            if self.hl then self.hl:Hide() end
            Retire(self)
        end)
        row:SetScript("OnHide", Retire)
        return row
    end
end

local function ReshowHovered(area, rows)
    if not area:IsMouseOver() then return end
    for _, row in ipairs(rows) do
        if UI.IsMouseFocus(row) then return row:GetScript("OnEnter")(row) end
    end
end

local function Fill(row, item, id, title, width)
    local L = UI.Layout
    Retire(row)
    row.item, row.id, row.title = item, id, title
    if row.hl then row.hl:Hide() end
    row:SetWidth(width)
    row.label:SetText(item.text)
    row.label:SetTextColor(UI.Style.Color(item.color or "white"))
    local room = width - 2 * L.LABEL_X
    if title then
        row.where:SetText(title)
        row.where:SetWidth(UI.TextWidth(row.where))
        room = room - row.where:GetWidth() - L.ROW_GAP
    end
    row.label:SetWidth(math.max(0, room))
end

local function Draw(page)
    local L = UI.Layout
    local area = page.area
    local ready, running = Today.Collect()
    local titles = {}
    for _, s in ipairs(ns.Hub.Sections()) do titles[s.id] = s.title end
    local offset = area:GetScroll()
    area:ReleaseAll()
    page.view, page.note = { headers = {}, rows = {} }, nil
    if #ready == 0 and #running == 0 then
        area:Hide()
        page.empty:Set({ heading = EMPTY })
        page.empty:Show()
        return
    end
    page.empty:Hide()
    area:Show()
    local width = area:ContentWidth()
    if width <= 0 then width = page:GetWidth() - 2 * L.PAD - area.gutter end
    local y = 0

    local function Place(frame, height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", area.content, "TOPLEFT", 0, -y)
        y = y + height
    end

    local function Group(name, list, fallback)
        if y > 0 then y = y + L.GROUP_GAP end
        local h = area:Acquire("header", page.newHeader)
        h:SetWidth(width)
        h:Set(name, name, #list, false)
        h:SetLocked(true)
        h:SetStatus(nil)
        page.view.headers[#page.view.headers + 1] = h
        Place(h, h:GetHeight())
        if #list == 0 then
            y = y + L.ROW_GAP
            local note = page.noteText
            note:ClearAllPoints()
            note:SetPoint("TOPLEFT", area.content, "TOPLEFT", L.LABEL_X, -y)
            note:SetHeight(note:GetStringHeight())
            note:Show()
            page.note = note
            y = y + note:GetStringHeight()
        end
        for _, item in ipairs(list) do
            y = y + L.ROW_GAP
            local id = item.section or fallback
            local title = titles[id]
            local row = title and area:Acquire("link", page.newLink) or area:Acquire("plain", page.newPlain)
            Fill(row, item, id, title, width)
            page.view.rows[#page.view.rows + 1] = row
            Place(row, row:GetHeight())
        end
    end

    page.noteText:Hide()
    Group(READY, ready)
    if #running > 0 then Group(RUNNING, running, "helpers") end
    area:SetContentHeight(y + L.BOTTOM)
    area:SetScroll(offset)
    ReshowHovered(area, page.view.rows)
end

local function Build(host, width, height)
    local L = UI.Layout
    local page = CreateFrame("Frame", nil, host)
    page:SetAllPoints(host)
    page:SetSize(width, height)
    page.headers, page.rows, page.view = {}, {}, { headers = {}, rows = {} }
    page.newLink, page.newPlain = NewRow(page, true), NewRow(page, false)
    page.newHeader = function(parent)
        local h = UI.ZoneHeader(parent)
        page.headers[#page.headers + 1] = h
        return h
    end
    page.head = CreateFrame("Frame", nil, page)
    page.head:SetPoint("TOPLEFT", page, "TOPLEFT", L.PAD, -L.PAD)
    page.head:SetPoint("TOPRIGHT", page, "TOPRIGHT", -L.PAD, -L.PAD)
    page.head:SetHeight(L.HEADER_H)
    page.title = UI.Style.Text(page.head, "heading")
    page.title:SetPoint("LEFT", page.head, "LEFT", 0, 0)
    page.title:SetText("Today")
    page.rule = page:CreateTexture(nil, "ARTWORK")
    page.rule:SetHeight(1)
    page.rule:SetPoint("TOPLEFT", page.head, "BOTTOMLEFT", 0, 0)
    page.rule:SetPoint("TOPRIGHT", page.head, "BOTTOMRIGHT", 0, 0)
    UI.PaintRule(page.rule)
    UI.OnLooksChanged(function() UI.PaintRule(page.rule) end)
    page.area = UI.ScrollArea(page)
    page.area:SetPoint("TOPLEFT", page.rule, "BOTTOMLEFT", 0, -L.ROW_GAP)
    page.area:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -L.PAD, L.BOTTOM)
    page.noteText = UI.Style.Text(page.area.content, "small", "grey")
    page.noteText:SetText(EMPTY)
    page.noteText:Hide()
    page.empty = UI.EmptyState(page)
    page.empty:SetPoint("CENTER", page.area, "CENTER", 0, 0)
    return page
end

Today.SECTION = {
    id = "today", group = "go", order = 10, title = "Today",
    build = Build,
    show = Draw,
    refresh = Draw,
}

ns.Hub.RegisterSection(Today.SECTION, nil)
