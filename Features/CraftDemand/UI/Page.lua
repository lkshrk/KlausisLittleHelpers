local _, ns = ...
local UI = ns.UI

local D = ns.CraftDemand
local Page = {}
D.Page = Page

local TOOL = 16
local REDRAW_EVERY = 400
local TICK = 60
local RELEARN_DELAY = 2
local COMMON = 1
local REFRESH_TIP = "Reads TradeSkillMaster's prices again."
local FOOTER = "Prices and sales come from TradeSkillMaster."
local CAPPED = "Showing %d of %d. Pick a profession to narrow."
local EVALUATING = "Evaluating %d of %d recipes"
local NO_TSM = { heading = "Crafting needs TradeSkillMaster.",
    text = "This page ranks every profession recipe by the gold it should earn a day. It reads TradeSkillMaster's regional sales data. "
        .. "After you install TradeSkillMaster, create the six custom sources that /klh demand setup lists." }
local COLUMNS = {
    { key = "name", flex = true },
    { key = "profession", width = 90, role = "small", color = "grey" },
    { key = "learned", width = 20, kind = "tool" },
    { key = "rate", width = 64, align = "RIGHT" },
    { key = "sold", width = 64, align = "RIGHT" },
    { key = "profit", width = 84, align = "RIGHT" },
    { key = "gold", width = 90, align = "RIGHT", color = "green" },
}
local WIDTHS = {}
for _, col in ipairs(COLUMNS) do WIDTHS[col.key] = col.width end
local LABELS = { { "name" }, { "profession", "Profession" }, { "rate", "Sale rate" }, { "sold", "Sold/day" }, { "profit", "Profit" },
    { "gold", "Gold/day" } }

local page, drawnAt

local function Tip(verb, ...)
    local lines = { { left = verb, gold = true } }
    for i = 1, select("#", ...) do lines[#lines + 1] = { left = (select(i, ...)), grey = true } end
    return lines
end

local function Choose(set, value)
    set(value)
    D.Scan.Start(D.Sort())
    ns.Hub.Refresh()
    Page.Update()
end

local function Now()
    return type(_G.time) == "function" and _G.time() or 0
end

local function Ago(m)
    return m.at and D.Format.Ago(Now() - m.at) or nil
end

local function Reason(m)
    return m.outdated and D.Store.REASONS[m.outdated] or nil
end

local function BandTip(m)
    if not m.at then return nil end
    local lines = { { left = "Scan", gold = true }, { left = m.passed .. " pass" .. UI.Style.SEP .. "of " .. UI.Plural(m.matched, "1 recipe", "%d recipes") },
        { left = "Scanned " .. Ago(m) } }
    local stamp = D.Format.Stamp(m.at)
    if stamp then lines[#lines + 1] = { left = stamp } end
    local reason = Reason(m)
    if reason then lines[#lines + 1] = { left = "Outdated. " .. reason, warn = true } end
    lines[#lines + 1] = { left = "Refresh reads TradeSkillMaster again.", grey = true }
    return lines
end

local function BandText(m)
    if m.state == "notsm" then return "Needs TradeSkillMaster" end
    if m.state == "setup" then return "TSM setup needed", table.concat(m.missing, ", ") end
    if m.state == "idle" then return "Not evaluated yet" end
    if m.state == "scanning" then return EVALUATING:format(m.done, m.total) end
    if m.outdated then return m.passed .. " pass", "|cff" .. UI.HexCode(UI.Style.Color("warn")) .. "outdated|r" end
    return m.passed .. " pass", "of " .. UI.Plural(m.matched, "1 recipe", "%d recipes")
end

local function EmptyText(m)
    if m.state == "setup" then return ("Create the TSM custom sources first: %s."):format(table.concat(m.missing, ", ")) end
    if m.state == "idle" then return "Recipes are not evaluated yet." end
    if m.matched > 0 and m.found > 0 then return nil end
    if m.matched > 0 then return ("No recipe matches %s."):format(m.search) end
    if m.state == "scanning" then return EVALUATING:format(m.done, m.total) .. "." end
    return "No recipe matches these filters."
end

local function FooterText(m)
    local tail = m.shown > m.listed and CAPPED:format(m.listed, m.shown) or FOOTER
    local ago = Ago(m)
    if not ago then return tail end
    local SEP = UI.Style.SEP
    local reason = Reason(m)
    if reason then return "Scanned " .. ago .. SEP .. "outdated" .. SEP .. reason .. SEP .. tail, "warn" end
    return "Scanned " .. ago .. SEP .. tail
end

local function RefreshTip()
    local m = page and page.model
    local reason = m and Reason(m)
    if reason then return Tip("Refresh", reason, REFRESH_TIP) end
    return Tip("Refresh", REFRESH_TIP)
end

local function ItemTip(row)
    if not row.item then return end
    local cut = row:IsCut("name") and row.recipe or nil
    local lines = row.teachTool:IsShown() and D.TeachTool.Hint(row.teachTool, { cut and { cut, "white" } }) or {}
    UI.ShowItemTooltip(row, row.item, #lines > (cut and 1 or 0) and lines or cut)
end

local function Teach(row, item)
    D.TeachTool.Set(row.teachTool, item)
end

local function CooldownTip(row)
    local cd = row.cd
    return cd and D.Remaining.Lines(row.recipe, cd.seconds, cd.spell, row.learned, _G.GetTime and _G.GetTime() or 0, cd.others) or nil
end

local function Click(row)
    if row.teachTool:IsShown() and D.TeachTool.Click(row.teachTool) then return end
    if not (row.item and _G.IsModifiedClick and _G.IsModifiedClick() and _G.HandleModifiedItemClick) then return end
    local link = D.Tsm.ItemLink(row.item)
    if link then _G.HandleModifiedItemClick(link) end
end

local function Row(panel, i)
    local row = panel.pool[i]
    if row then return row end
    row = UI.TableRow(panel:Body(), { columns = COLUMNS, onClick = Click })
    row:HookScript("OnEnter", ItemTip)
    row.teachTool = D.TeachTool.Create(row)
    row:SetTool("learned", row.teachTool)
    panel.pool[i] = row
    return row
end

local function Header(panel, key)
    local h = panel.headers[key]
    if h then return h end
    h = UI.ZoneHeader(panel:Body(), function(which, collapsed)
        D.SetCollapsed(which, collapsed)
        Page.Update()
    end)
    panel.headers[key] = h
    return h
end

local function FillRow(row, r, single)
    local file = D.Tsm.ItemIcon(r.item)
    local c = r.cells
    local quality = r.quality or D.Tsm.ItemQuality(r.item)
    row.item, row.recipe, row.cd, row.learned = r.item, r.name, r.cd, r.learned
    row.shown, row.single, row.unrated = r, single, quality == nil
    Teach(row, r.teach)
    row:ShowColumn("profession", not single)
    row:Set({ iconFile = file, icon = not file and "itemUnknown" or nil, tooltip = {}, cells = {
        name = { text = r.name, color = quality and quality ~= COMMON and { UI.Style.QualityColor(quality) } or nil, icon = r.cooldown and "upcoming" or nil, iconTip = r.cd and CooldownTip or nil }, profession = { text = r.profession },
        learned = { done = r.learned, tool = r.teach ~= nil }, rate = c.rate, sold = c.sold, profit = c.profit, gold = c.gold } })
    if row.hover and not row.toolHover then ItemTip(row) end
    if row.teachTool.klhHover then D.TeachTool.Tip(row.teachTool) end
end

local function Order(key)
    D.SetOrder(key)
    Page.Update()
end

local function Columns(panel, m)
    local rights, list = UI.TableRights(COLUMNS), {}
    for _, label in ipairs(LABELS) do
        local key = label[1]
        local col = { key = key, text = label[2], onClick = Order, sort = m.order.key == key and m.order.dir or nil }
        local professionLeft = panel:BodyWidth() - rights.profession - WIDTHS.profession
        if key == "name" then
            col = { key = key, frame = page.search, left = 0, width = math.min(D.SearchHead.WIDTH, professionLeft - UI.Grid.GUTTER) }
        elseif key == "profession" then
            col.left = professionLeft
        else
            col.right = rights[key]
        end
        if key ~= "profession" or not m.single then list[#list + 1] = col end
    end
    return list
end

local function Fill(panel, m)
    local frames, used = {}, 0
    for _, section in ipairs(m.sections) do
        local h = Header(panel, section.key)
        h:Set(section.key, section.title, section.count, section.collapsed)
        h:SetLocked(section.locked)
        frames[#frames + 1] = h
        for _, r in ipairs(section.rows) do
            used = used + 1
            local row = Row(panel, used)
            FillRow(row, r, m.single)
            frames[#frames + 1] = row
        end
    end
    local tsm = m.state ~= "notsm"
    panel:SetColumns(tsm and Columns(panel, m) or {})
    local text = tsm and EmptyText(m)
    panel:SetEmpty(not tsm and NO_TSM or text and { heading = text } or nil)
    panel:Stack(frames)
    if tsm then panel:SetFooter(FooterText(m)) else panel:SetFooter(nil) end
end

local function Draw(owner)
    local m = D.View.Model()
    owner.model = m
    drawnAt = m.done
    local band = owner.band
    band:SetSummary(BandText(m))
    band.profile:SetState(m.sort)
    band.profession:SetState(m.choice)
    band.learned:SetState(m.learned)
    owner.search:Sync()
    band:SetSummaryTip(BandTip(m))
    band.refresh:SetShown(m.state == "ready" or m.state == "scanning")
    local tsm = m.state ~= "notsm"
    for _, b in ipairs(band.dropdowns) do b:SetShown(tsm) end
    owner.search:SetShown(tsm)
    if m.outdated then band.refresh:SetIdle({ UI.Style.Color("warn") }, 1) else band.refresh:SetIdle(nil, UI.IDLE_ALPHA) end
    owner.agoText, owner.wasOutdated = Ago(m), m.outdated
    band:Layout()
    ns.Hub.Call(Fill, owner.panel, m)
end

local EVENTS = { "GET_ITEM_INFO_RECEIVED", "NEW_RECIPE_LEARNED", "TRADE_SKILL_LIST_UPDATE" }

local function Watch(owner, on)
    for _, event in ipairs(EVENTS) do
        pcall(on and owner.RegisterEvent or owner.UnregisterEvent, owner, event)
    end
end

local function Visible()
    return page ~= nil and page:IsVisible() and true or false
end

local function Closed()
    return not ns.Hub.IsShown() or ns.Hub.Current() ~= Page.HubSection.id
end

local function Build(host, width, height)
    local owner = CreateFrame("Frame", nil, host)
    page = owner
    owner:SetAllPoints(host)
    owner:SetSize(width, height)
    local band = UI.TitleBand(owner)
    owner.band = band
    band:SetTitle("Crafting")
    band.profile = UI.FilterButton(band, { label = "Profile", arrow = true, choices = D.View.PROFILES,
        onPick = function(key) Choose(D.SetSort, key) end,
        detail = function(key)
            local p = D.Logic.Profile(key)
            return p and ("Judged by your TSM sources %s and %s."):format(p.profit, p.gold)
        end })
    band.profession = UI.FilterButton(band, { label = "Profession", arrow = true, choices = D.View.Choices,
        onPick = function(key) Choose(D.SetProfession, key) end })
    band.learned = UI.FilterButton(band, { label = "Recipes", arrow = true, choices = D.View.LEARNED,
        onPick = function(key) Choose(D.SetLearned, key) end })
    band.dropdowns = { band.profile, band.profession, band.learned }
    band.refresh = UI.IconButton(band, { icon = "refresh", size = TOOL, dot = true, idleAlpha = UI.IDLE_ALPHA,
        tooltip = RefreshTip,
        onClick = function()
            D.Scan.Refresh(D.Sort())
            ns.Hub.Refresh()
            Page.Update()
        end })
    band.refresh:Hide()
    band:SetActions({ band.refresh, band.learned, band.profession, band.profile })
    local panel = UI.Panel(owner, { slot = { 0, UI.Grid.COLS, 0, UI.Grid.TRACKS }, scroll = true, footer = true })
    panel.gridName, panel.pool, panel.headers = "recipes", {}, {}
    owner.panel, owner.panels = panel, { panel }
    owner.search = D.SearchHead.Create(panel.header, Page.Update)
    Watch(owner, true)
    owner:SetScript("OnShow", function(self) Watch(self, true) end)
    owner:SetScript("OnEvent", function(self, event, itemID)
        if event ~= "GET_ITEM_INFO_RECEIVED" then
            if self.relearnDue then return end
            self.relearnDue = true
            return _G.C_Timer.After(RELEARN_DELAY, function()
                self.relearnDue = nil
                if Visible() then D.Scan.Relearn(D.Sort(), Visible) end
            end)
        end
        itemID = ns.Plain.Number(itemID)
        for _, row in ipairs(itemID and panel.pool or {}) do
            if row.teachTool.item == itemID then Teach(row, itemID) end
            if row.unrated and row.item == itemID and row:IsShown() then FillRow(row, row.shown, row.single) end
        end
    end)
    owner:SetScript("OnUpdate", function(self, elapsed)
        self.waited = (self.waited or 0) + (elapsed or 0)
        if self.waited < TICK then return end
        self.waited = 0
        for _, row in ipairs(panel.pool) do row:Retip() end
        local m = self.model
        if not (m and m.at) then return end
        if Ago(m) ~= self.agoText or D.Scan.Outdated(m.sort) ~= self.wasOutdated then Page.Update() end
    end)
    owner:SetScript("OnHide", function(self)
        Watch(self, false)
        if Closed() then
            self.search:Clear()
        else
            _G.C_Timer.After(0, function()
                if not self:IsShown() and Closed() then self.search:Clear() end
            end)
        end
        D.TeachTool.CloseMenu()
        for _, b in ipairs(band.dropdowns) do
            if UI.IsMenuOpen(b) then return UI.CloseMenus() end
        end
    end)
    return owner
end

local function Show(owner)
    if D.Tsm.Available() then D.Scan.Start(D.Sort()) end
    D.Scan.Relearn(D.Sort(), Visible)
    Draw(owner)
end

function Page.Update()
    if not (page and page:IsVisible()) then return end
    ns.Hub.Call(ns.Hub.Pass, Draw, page)
    ns.Hub.Drawn(Page.HubSection.id)
end

function Page.OnScan(sort)
    local info = D.Scan.Info(sort)
    if info and info.complete then ns.Hub.Refresh() end
    if not (page and page:IsVisible()) or sort ~= D.Sort() or not info then return end
    local empty = page.model and page.model.listed == 0
    if info.complete or empty or info.done - (drawnAt or 0) >= REDRAW_EVERY then return Page.Update() end
    page.band:SetSummary(EVALUATING:format(info.done, info.total))
end

Page.HubSection = {
    id = "crafting", group = "track", order = 15, title = "Crafting", icon = "hubCrafting", listMissing = true,
    build = Build,
    onEscape = function(owner)
        if D.Search() == "" then return false end
        owner.search:Clear()
        Page.Update()
        return true
    end,
    show = function(owner) Show(owner) end,
    count = function() return D.View.Count() end,
    refresh = function(owner) if owner then Draw(owner) end end,
}
