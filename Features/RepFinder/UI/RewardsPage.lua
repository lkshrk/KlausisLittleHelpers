local _, ns = ...
local UI = ns.UI
local R = ns.RepFinder
local ROW_HEIGHT, ICON_SIZE = 38, 30
local TEXT_GAP, EDGE, NOTICE_ROOM, FALLBACK_WIDTH = 8, 4, 36, 740
local SOURCE_WIDTH, PLAIN_WIDTH, LINK_HEIGHT, DONE_GAP = 190, 120, 18, 3
local CostText
local BASE_HINT = "Base price from the game data; your reputation discount may lower it."
local function HasBase(components)
    for _, component in ipairs(components or {}) do
        if component.kind == "money" and component.base then return true end
    end
    return false
end
local function SourceText(source, quest)
    if type(source) ~= "table" then return nil end
    if source.kind == "drop" then return "World drop" end
    if quest then return R.RewardQuestText(quest) end
end
local function Number(value)
    return not (_G.issecretvalue and _G.issecretvalue(value)) and type(value) == "number"
end
local function Secret(value)
    return _G.issecretvalue and _G.issecretvalue(value)
end
local function Text(value)
    if not Secret(value) and type(value) == "string" and value ~= "" then return value end
end
local function Affordable(component)
    local held
    if component.kind == "item" then
        local n, known = ns.Bags.Count(component.id, "reagents")
        held = known and n or nil
    elseif component.kind == "currency" and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(component.id)
        if not (_G.issecretvalue and _G.issecretvalue(info)) and type(info) == "table" then held = info.quantity end
    elseif component.kind == "money" and _G.GetMoney then
        held = _G.GetMoney()
    end
    if Number(held) and Number(component.amount) then return held >= component.amount end
end
local function Unavailable(row)
    if R.RewardItems.Failed(row.itemID) then return true end
    for _, component in ipairs(row.components or {}) do
        if component.kind == "item" and R.RewardItems.Failed(component.id) then return true end
    end
    return false
end
local function UpdateItem(row)
    local name, icon, quality = R.RewardItems.Get(row.itemID)
    row.title:SetText(name .. (row.components and row.components.quantity and (" x" .. row.components.quantity) or ""))
    local r, g, b = R.UI.Style.QualityColor(quality)
    row.title:SetTextColor(r, g, b)
    row.icon:SetTexture(icon or UI.Textures.Asset("itemUnknown"))
    row.unavailable = Unavailable(row)
end
local function Link(row, handlers)
    local link = CreateFrame("Frame", nil, row)
    link:SetHeight(LINK_HEIGHT)
    link:SetPoint("LEFT", row.cost, "LEFT", 0, 0)
    link:SetPoint("RIGHT", row.cost, "RIGHT", 0, 0)
    link:EnableMouse(true)
    link:SetScript("OnEnter", function(self)
        row.wash:Show()
        if row.quest then UI.ShowLinesTooltip(self, R.RewardQuestLines(row.quest)) end
    end)
    link:SetScript("OnLeave", function() row.wash:Hide(); UI.HideTooltip() end)
    link:SetScript("OnMouseUp", function(_, button)
        local action = button == "LeftButton" and R.RewardQuestAction(row.quest)
        if action and handlers.onQuest then handlers.onQuest(row.quest, action) end
    end)
    link:Hide()
    return link
end
local function Row(parent, handlers)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", EDGE, 0)
    UI.Textures.CropIcon(row.icon)
    row.title = R.UI.Style.Text(row, "body")
    row.title:SetPoint("LEFT", row.icon, "RIGHT", TEXT_GAP, 0)
    row.title:SetWordWrap(false)
    row.cost = R.UI.Style.Text(row, "small", "grey")
    row.cost:SetPoint("RIGHT", row, "RIGHT", -TEXT_GAP, 0)
    row.cost:SetWordWrap(false)
    row.dash = R.UI.Style.Text(row, "body", "grey")
    row.dash:SetPoint("RIGHT", row, "RIGHT", -TEXT_GAP, 0)
    row.dash:SetText("-")
    row.sourceDone = row:CreateTexture(nil, "ARTWORK")
    row.sourceDone:SetPoint("RIGHT", row.cost, "LEFT", -DONE_GAP, 0)
    row.prices = {}
    row.wash = UI.HoverWash(row, { manual = true })
    row.link = Link(row, handlers)
    row:SetScript("OnEnter", function(self)
        self.wash:Show()
        local text = self.components and ("Cost: " .. CostText(self.components)) or SourceText(self.source, self.quest) or "Cost unknown; it may not be sold by a vendor."
        if HasBase(self.components) then text = text .. "\n* " .. BASE_HINT end
        if self.raceLine then text = text .. "\n" .. self.raceLine end
        UI.ShowItemTooltip(self, self.itemID, self.unavailable and (text .. "\nClick to retry loading this item.") or text)
    end)
    row:SetScript("OnLeave", function(self) self.wash:Hide(); UI.HideTooltip() end)
    local function Retry(self)
        if not self.unavailable then return end
        R.RewardItems.Retry(self.itemID)
        for _, component in ipairs(self.components or {}) do
            if component.kind == "item" then R.RewardItems.Retry(component.id) end
        end
        self:UpdateCosts()
        UpdateItem(self)
    end
    row:SetScript("OnClick", Retry)
    function row:UpdateCosts()
        for _, price in ipairs(self.prices) do price:Hide(); price.component = nil end
        local known = self.components and #self.components > 0
        for _, component in ipairs(self.components or {}) do
            if component.kind ~= "item" and component.kind ~= "currency" and component.kind ~= "money" then known = false end
        end
        local base = known and HasBase(self.components)
        local quest = not known and self.quest or nil
        local source = not known and SourceText(self.source, quest)
        self.cost:SetWidth(0)
        self.cost:SetText(base and "*" or source or "")
        self.dash:SetShown(not known and not source)
        if not known then self.cost:SetWidth(quest and math.min(SOURCE_WIDTH, math.ceil(UI.TextWidth(self.cost))) or PLAIN_WIDTH) end
        self.cost:SetAlpha(quest and quest.profession and UI.IDLE_ALPHA or 1)
        self.link:SetShown(R.RewardQuestAction(quest) ~= nil)
        local right = self.cost
        local done = quest ~= nil and quest.done
        self.sourceDone:SetShown(done)
        if done then
            self.sourceDone:SetSize(R.UI.MarkDone(self.sourceDone, R.UI.Layout.SMALL_ICON))
            right = self.sourceDone
        end
        if known then
            local parts = {}
            for _, component in ipairs(self.components) do
                local short = Affordable(component) == false
                if component.kind == "money" then
                    local amount = component.amount
                    for _, unit in ipairs({ { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }) do
                        local n = math.floor(amount / unit[1])
                        amount = amount % unit[1]
                        if n > 0 then parts[#parts + 1] = { kind = "money", amount = n, unit = unit[2], base = component.base, short = short } end
                    end
                    if component.amount == 0 then parts[#parts + 1] = { kind = "money", amount = 0, unit = "Copper", base = component.base, short = short } end
                else
                    parts[#parts + 1] = { component = component, short = short }
                end
            end
            for i = #parts, 1, -1 do
                local part = parts[i]
                local component = part.component or part
                local price = self.prices[i]
                if not price then
                    price = CreateFrame("Button", nil, self)
                    price:SetHeight(18)
                    price.icon = price:CreateTexture(nil, "ARTWORK")
                    price.icon:SetSize(14, 14)
                    price.icon:SetPoint("RIGHT", price, "RIGHT", 0, 0)
                    price.amount = R.UI.Style.Text(price, "small", "grey")
                    price.amount:SetPoint("RIGHT", price.icon, "LEFT", -3, 0)
                    price:SetScript("OnEnter", function(button)
                        self.wash:Show()
                        local c = button.component
                        if c.kind == "item" then
                            UI.ShowItemTooltip(button, c.id)
                        elseif c.kind == "currency" then
                            UI.ShowCurrencyTooltip(button, c.id)
                        else
                            UI.ShowLinesTooltip(button, { { left = c.unit, gold = true }, c.base and { left = BASE_HINT, grey = true } or nil })
                        end
                    end)
                    price:SetScript("OnLeave", function() self.wash:Hide(); UI.HideTooltip() end)
                    price:SetScript("OnClick", function() Retry(self) end)
                    self.prices[i] = price
                end
                price.component = component
                local icon
                if component.kind == "item" then
                    local _; _, icon = R.RewardItems.Get(component.id)
                elseif component.kind == "currency" then
                    local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(component.id)
                    if not (_G.issecretvalue and _G.issecretvalue(info)) and type(info) == "table" then
                        icon = info.iconFileID
                    end
                elseif component.kind == "money" then
                    icon = UI.Textures.Asset("money" .. component.unit)
                end
                price.icon:SetTexture(icon or UI.Textures.Asset("itemUnknown"))
                price.amount:SetTextColor(R.UI.Style.Color(part.short and "red" or "white"))
                price.amount:SetText(UI.FormatNumber(component.amount))
                price:SetWidth(math.max(1, UI.TextWidth(price.amount)) + 17)
                price:ClearAllPoints()
                local last = i == #parts
                price:SetPoint("RIGHT", right, (last and not base) and "RIGHT" or "LEFT", last and (base and -2 or 0) or -6, 0)
                price:Show()
                right = price
            end
        end
        self.title:ClearAllPoints()
        self.title:SetPoint("LEFT", self.icon, "RIGHT", TEXT_GAP, 0)
        self.title:SetPoint("RIGHT", right, "LEFT", -TEXT_GAP, 0)
    end
    row:HookScript("OnHide", function() UI.HideTooltip() end)
    return row
end
CostText = function(components)
    if not components or #components == 0 then return "Cost unknown" end
    local parts = {}
    for _, component in ipairs(components) do
        if component.kind == "item" then
            local name, icon = R.RewardItems.Get(component.id)
            parts[#parts + 1] = UI.FormatNumber(component.amount) .. " " .. (icon and ("|T" .. icon .. ":14|t ") or "") .. name
        elseif component.kind == "money" then
            local text = _G.GetMoneyString and _G.GetMoneyString(component.amount, true)
            parts[#parts + 1] = (Text(text) or (UI.FormatNumber(component.amount) .. " copper")) .. (component.base and "*" or "")
        elseif component.kind == "currency" then
            local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(component.id)
            local name = not Secret(info) and type(info) == "table" and info.name
            parts[#parts + 1] = UI.FormatNumber(component.amount) .. " " .. (Text(name) or ("Currency " .. component.id))
        else
            return "Cost unknown"
        end
    end
    return table.concat(parts, ", ")
end
function R.UI.RewardsPage(parent, handlers)
    handlers = handlers or {}
    local function NewRow(p) return Row(p, handlers) end
    local page = CreateFrame("Frame", nil, parent)
    page.area = UI.ScrollArea(page)
    page.area:SetAllPoints()
    page.notice = R.UI.Style.Text(page.area.content, "small", "grey")
    page.notice:SetPoint("TOPLEFT", page.area.content, "TOPLEFT", 0, 0)
    page.notice:SetPoint("RIGHT", page.area.content, "RIGHT", -TEXT_GAP, 0)
    page.empty = UI.EmptyState(page)
    page.empty:SetPoint("CENTER", page, "CENTER", 0, 0)
    page.closed = {}
    function page:Update(fm)
        local same = self.faction == fm.faction.id
        self.faction, self.fm = fm.faction.id, fm
        if not same then self.area:ScrollToTop() end
        local offset = self.area:GetScroll()
        self.area:ReleaseAll()
        self.rows, self.headers, self.vendors = {}, {}, {}
        local L = ns.RepFinderLogic
        local groups = L.RewardGroupsOf(fm)
        local listed = #groups > 0
        self.notice:SetText(fm.currency and "Costs are vendor prices." or "Catalog may be incomplete; costs are vendor prices.")
        self.notice:SetShown(listed)
        self.empty:SetShown(not listed)
        if not listed then
            self.empty:Set({ icon = fm.faction.icon, heading = "No reputation rewards in WoW Forever." })
        end
        local reaction = fm.standing and fm.standing.reaction or 0
        local Lay = R.UI.Layout
        local y, width = NOTICE_ROOM, self.area:ContentWidth()
        if width <= 0 then width = FALLBACK_WIDTH end
        local function Header()
            return self.area:Acquire("header", function(p)
                return UI.ZoneHeader(p, function(key, closed)
                    self.closed[key] = closed or nil
                    self:Update(self.fm)
                end)
            end)
        end
        local vendors = listed and R.RewardVendors(self.faction, fm.currency and fm.faction.vendors) or {}
        local costs = L.RewardCostsOf(fm)
        if #vendors > 0 then
            local header, key = Header(), self.faction .. ":vendors"
            header:SetWidth(width)
            header:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", 0, -y)
            header:Set(key, "Vendors", #vendors, self.closed[key])
            header:SetStatus(nil)
            self.headers[#self.headers + 1] = header
            y = y + header:GetHeight()
            if not self.closed[key] then
                for _, vendor in ipairs(vendors) do
                    y = y + Lay.ROW_GAP
                    local line = self.area:Acquire("vendor", R.UI.VendorLine)
                    line:Set(vendor, width)
                    line:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", 0, -y)
                    self.vendors[#self.vendors + 1] = line
                    y = y + line:GetHeight()
                end
            end
        end
        for _, group in ipairs(groups) do
            if #self.headers > 0 then y = y + Lay.GROUP_GAP end
            local header = Header()
            local key = self.faction .. ":" .. group.reaction
            header:SetWidth(width)
            header:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", 0, -y)
            header:Set(key, group.standing, #group.items, self.closed[key])
            local status
            if not fm.currency then status = reaction >= group.reaction and "done" or "lockQuest" end
            header:SetStatus(status)
            self.headers[#self.headers + 1] = header
            y = y + header:GetHeight()
            if not self.closed[key] then
                y = y + Lay.ROW_GAP
                local columns = width < 600 and 1 or 2
                local colWidth = (width - (columns - 1) * Lay.ROW_GAP) / columns
                for i, id in ipairs(group.items) do
                    local row = self.area:Acquire("row", NewRow)
                    row.itemID = id
                    row.components = costs and costs[id]
                    local sources = ns.Data.RepRewardSources and ns.Data.RepRewardSources[self.faction]
                    row.source = sources and sources[id]
                    row.quest = R.RewardQuest(fm, row.source)
                    row.raceLine = group.race and L.RaceLine(fm.raceName, group.from[id]) or nil
                    UpdateItem(row)
                    row:UpdateCosts()
                    row:SetWidth(colWidth)
                    row:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", ((i - 1) % columns) * (colWidth + Lay.ROW_GAP), -(y + math.floor((i - 1) / columns) * (ROW_HEIGHT + Lay.ROW_GAP)))
                    self.rows[#self.rows + 1] = row
                end
                local lines = math.ceil(#group.items / columns)
                y = y + lines * ROW_HEIGHT + (lines - 1) * Lay.ROW_GAP
            end
        end
        self.area:SetContentHeight(y)
        self.area:SetScroll(offset)
    end
    return page
end
