local _, ns = ...
local UI = ns.UI
local R = ns.RepFinder
local ROW_HEIGHT, ICON_SIZE = 38, 30
local CostText
local function Number(value)
    return not (_G.issecretvalue and _G.issecretvalue(value)) and type(value) == "number"
end
local function Affordable(component)
    local held
    if component.kind == "item" and C_Item and C_Item.GetItemCount then
        held = C_Item.GetItemCount(component.id, false, false, true)
    elseif component.kind == "currency" and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
        local info = C_CurrencyInfo.GetCurrencyInfo(component.id)
        if not (_G.issecretvalue and _G.issecretvalue(info)) and type(info) == "table" then held = info.quantity end
    elseif component.kind == "money" and _G.GetMoney then
        held = _G.GetMoney()
    end
    if Number(held) and Number(component.amount) then return held >= component.amount end
end
local function UpdateItem(row)
    local name, icon, quality = R.RewardItems.Get(row.itemID)
    local color = Number(quality) and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[quality]
    row.title:SetText(name .. (row.components and row.components.quantity and (" x" .. row.components.quantity) or ""))
    row.title:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
    row.icon:SetTexture(icon or 134400)
end
local function Row(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ICON_SIZE, ICON_SIZE)
    row.icon:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.title = R.UI.Style.Text(row, "body")
    row.title:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.title:SetWordWrap(false)
    row.cost = R.UI.Style.Font(row, "GameFontHighlightSmall", "grey")
    row.cost:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.cost:SetWordWrap(false)
    row.prices = {}
    row:SetScript("OnEnter", function(self)
        UI.ShowItemTooltip(self, self.itemID, self.components and ("Vendor purchase cost: " .. CostText(self.components)) or "Cost unknown; acquisition may not be a purchase.")
    end)
    row:SetScript("OnLeave", function() UI.HideTooltip() end)
    local function Retry(self)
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
        self.cost:SetText(known and "" or "Cost unknown")
        local right = self.cost
        if known then
            local parts = {}
            local affordable = true
            for _, component in ipairs(self.components) do
                if Affordable(component) == false then affordable = false end
            end
            for _, component in ipairs(self.components) do
                if component.kind == "money" then
                    local amount = component.amount
                    for _, unit in ipairs({ { 10000, "Gold" }, { 100, "Silver" }, { 1, "Copper" } }) do
                        local n = math.floor(amount / unit[1])
                        amount = amount % unit[1]
                        if n > 0 then parts[#parts + 1] = { kind = "money", amount = n, unit = unit[2] } end
                    end
                    if component.amount == 0 then parts[#parts + 1] = { kind = "money", amount = 0, unit = "Copper" } end
                else
                    parts[#parts + 1] = component
                end
            end
            for i = #parts, 1, -1 do
                local component = parts[i]
                local price = self.prices[i]
                if not price then
                    price = CreateFrame("Button", nil, self)
                    price:SetHeight(18)
                    price.icon = price:CreateTexture(nil, "ARTWORK")
                    price.icon:SetSize(14, 14)
                    price.icon:SetPoint("RIGHT", price, "RIGHT", 0, 0)
                    price.amount = R.UI.Style.Font(price, "GameFontHighlightSmall", "grey")
                    price.amount:SetPoint("RIGHT", price.icon, "LEFT", -3, 0)
                    price:SetScript("OnEnter", function(button)
                        local c = button.component
                        if c.kind == "item" then
                            UI.ShowItemTooltip(button, c.id)
                        elseif c.kind == "currency" then
                            GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
                            GameTooltip:SetCurrencyByID(c.id)
                            GameTooltip:Show()
                        else
                            UI.ShowTooltip(button, c.unit)
                        end
                    end)
                    price:SetScript("OnLeave", function() UI.HideTooltip() end)
                    price:SetScript("OnClick", function() Retry(self) end)
                    self.prices[i] = price
                end
                price.component = component
                local icon
                if component.kind == "item" then
                    local _; _, icon = R.RewardItems.Get(component.id)
                elseif component.kind == "currency" then
                    local info = C_CurrencyInfo.GetCurrencyInfo(component.id)
                    if not (_G.issecretvalue and _G.issecretvalue(info)) and type(info) == "table" then
                        icon = info.iconFileID
                    end
                elseif component.kind == "money" then
                    icon = "Interface\\MoneyFrame\\UI-" .. component.unit .. "Icon"
                end
                price.icon:SetTexture(icon or 134400)
                if not affordable then
                    local r, g, b = _G.DISABLED_FONT_COLOR:GetRGB()
                    price.amount:SetTextColor(r, g, b)
                else
                    price.amount:SetTextColor(1, 1, 1)
                end
                price.amount:SetText(tostring(component.amount))
                price:SetWidth(math.max(1, UI.TextWidth(price.amount)) + 17)
                price:ClearAllPoints()
                price:SetPoint("RIGHT", right, i == #parts and "RIGHT" or "LEFT", i == #parts and 0 or -6, 0)
                price:Show()
                right = price
            end
        end
        self.title:ClearAllPoints()
        self.title:SetPoint("LEFT", self.icon, "RIGHT", 8, 0)
        self.title:SetPoint("RIGHT", right, "LEFT", -8, 0)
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
            parts[#parts + 1] = component.amount .. " " .. (icon and ("|T" .. icon .. ":14|t ") or "") .. name
        elseif component.kind == "money" then
            parts[#parts + 1] = component.amount .. " copper"
        elseif component.kind == "currency" then
            parts[#parts + 1] = component.amount .. " currency " .. component.id
        else
            return "Cost unknown"
        end
    end
    return table.concat(parts, ", ")
end
function R.UI.RewardsPage(parent)
    local page = CreateFrame("Frame", nil, parent)
    page.area = UI.ScrollArea(page)
    page.area:SetAllPoints()
    page.notice = R.UI.Style.Font(page.area.content, "GameFontHighlightSmall", "grey")
    page.notice:SetPoint("TOPLEFT", page.area.content, "TOPLEFT", 0, 0)
    page.notice:SetPoint("RIGHT", page.area.content, "RIGHT", -8, 0)
    page.closed = {}
    function page:Update(fm)
        local same = self.faction == fm.faction.id
        self.faction, self.fm = fm.faction.id, fm
        if not same then self.area:ScrollToTop() end
        local offset = self.area:GetScroll()
        self.area:ReleaseAll()
        self.rows, self.headers = {}, {}
        local groups = ns.RepFinderLogic.RewardGroups(fm.rewards)
        self.notice:SetText(#groups > 0 and "Catalog is incomplete. Listed costs are vendor prices; other acquisition is unknown and may include quests. Click unavailable items to retry." or "No verified rewards are listed; the catalog is incomplete and acquisition is unknown.")
        local y, width = 36, self.area:ContentWidth()
        if width <= 0 then width = 740 end
        for _, group in ipairs(groups) do
            local header = self.area:Acquire("header", function(p)
                return R.UI.ZoneHeader(p, function(key, closed)
                    self.closed[key] = closed or nil
                    self:Update(self.fm)
                end)
            end)
            local key = self.faction .. ":" .. group.reaction
            header:SetWidth(width)
            header:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", 0, -y)
            header:Set(key, "Item requires " .. group.standing, #group.items, self.closed[key])
            self.headers[#self.headers + 1] = header
            y = y + 26
            if not self.closed[key] then
                local columns = width < 600 and 1 or 2
                local colWidth = width / columns
                for i, id in ipairs(group.items) do
                    local row = self.area:Acquire("row", Row)
                    row.itemID = id
                    local costs = ns.Data.RepRewardCosts and ns.Data.RepRewardCosts[self.faction]
                    row.components = costs and costs[id]
                    UpdateItem(row)
                    row:UpdateCosts()
                    row:SetWidth(colWidth)
                    row:SetPoint("TOPLEFT", self.area.content, "TOPLEFT", ((i - 1) % columns) * colWidth, -(y + math.floor((i - 1) / columns) * ROW_HEIGHT))
                    self.rows[#self.rows + 1] = row
                end
                y = y + math.ceil(#group.items / columns) * ROW_HEIGHT
            end
            y = y + 4
        end
        self.area:SetContentHeight(y)
        self.area:SetScroll(offset)
    end
    return page
end
