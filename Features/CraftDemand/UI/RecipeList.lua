local _, ns = ...
local UI = ns.UI

local D = ns.CraftDemand
local RL = {}
D.RecipeList = RL

local COMMON = 1
RL.COLUMNS = {
    { key = "name", flex = true },
    { key = "profession", width = 90, role = "small", color = "grey" },
    { key = "learned", width = 20, kind = "tool" },
    { key = "rate", width = 64, align = "RIGHT" },
    { key = "sold", width = 64, align = "RIGHT" },
    { key = "profit", width = 84, align = "RIGHT" },
    { key = "gold", width = 90, align = "RIGHT", color = "green" },
}

local function ItemTip(row)
    if not row.item then return end
    local cut = row:IsCut("name") and row.recipe or nil
    local lines = row.teachTool:IsShown() and D.TeachTool.Hint(row.teachTool, { cut and { cut, "white" } }) or {}
    UI.ShowItemTooltip(row, row.item, #lines > (cut and 1 or 0) and lines or cut)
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

local function FillRow(row, r, single)
    local file = D.Tsm.ItemIcon(r.item)
    local c = r.cells
    local quality = r.quality or D.Tsm.ItemQuality(r.item)
    row.item, row.recipe, row.cd, row.learned = r.item, r.name, r.cd, r.learned
    row.shown, row.single, row.unrated = r, single, quality == nil
    D.TeachTool.Set(row.teachTool, r.teach)
    row:ShowColumn("profession", not single)
    row:Set({ iconFile = file, icon = not file and "itemUnknown" or nil, tooltip = {}, cells = {
        name = { text = r.name, color = quality and quality ~= COMMON and { UI.Style.QualityColor(quality) } or nil, icon = r.cooldown and "upcoming" or nil, iconTip = r.cd and CooldownTip or nil }, profession = { text = r.profession },
        learned = { done = r.learned, tool = r.teach ~= nil }, rate = c.rate, sold = c.sold, profit = c.profit, gold = c.gold } })
    if row.hover and not row.toolHover then ItemTip(row) end
    if row.teachTool.klhHover then D.TeachTool.Tip(row.teachTool) end
end

local function SetupHeader(frame, top)
    frame.header = UI.ZoneHeader(frame, function(which, collapsed)
        D.SetCollapsed(which, collapsed)
        D.Page.Update()
    end)
    frame.header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -top)
end

local function SetupRow(frame)
    local row = UI.TableRow(frame, { columns = RL.COLUMNS, onClick = Click })
    row:HookScript("OnEnter", ItemTip)
    row.teachTool = D.TeachTool.Create(row)
    row:SetTool("learned", row.teachTool)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.row = row
end

function RL.Create(panel)
    local L = UI.Layout
    local list
    local function InitHeader(frame, item)
        local section = item.section
        frame.header:SetWidth(list:ContentWidth())
        frame.header:Set(section.key, section.title, section.count, section.collapsed)
        frame.header:SetLocked(section.locked)
    end
    local kinds = {
        first = { extent = L.HEADER_H + L.ROW_GAP, setup = function(frame) SetupHeader(frame, 0) end, init = InitHeader },
        header = { extent = L.GROUP_GAP + L.HEADER_H, setup = function(frame) SetupHeader(frame, L.GROUP_GAP - L.ROW_GAP) end,
            init = InitHeader },
        row = { extent = L.HEADER_H + L.ROW_GAP, setup = SetupRow, init = function(frame, ref)
            frame.row:SetRowWidth(list:ContentWidth())
            FillRow(frame.row, D.View.Row(ref.entry, ref.e), panel.single)
        end },
    }
    list = UI.ScrollList(panel:Body(), panel:BodyWidth(), panel:BodyHeight(), { kinds = kinds })
    panel.headerItems = {}
    return list
end

function RL.ForEachRow(panel, fn)
    panel.list:ForEachFrame(function(frame) if frame.row then fn(frame.row) end end)
end

local function Enter(frame)
    local fn = frame:IsShown() and frame:IsMouseOver() and frame:GetScript("OnEnter")
    if fn then fn(frame) end
end

-- Headers are reused per position; rows are the view's own refs, so an unchanged redraw allocates only the array.
local function Items(panel, m)
    local items, heads = {}, panel.headerItems
    for i, section in ipairs(m.sections) do
        local head = heads[i] or {}
        heads[i] = head
        head.kind, head.section = i == 1 and "first" or "header", section
        items[#items + 1] = head
        for _, ref in ipairs(section.rows) do items[#items + 1] = ref end
    end
    for i = #m.sections + 1, #heads do heads[i] = nil end
    return items
end

-- Refill only while the stored rows are the memo's own refs; new refs would leave copies behind.
local function SameRefs(panel, m)
    local last = panel.drawnRows or {}
    local same = #last == #m.sections
    for i, section in ipairs(m.sections) do
        same = same and last[i] == section.rows
        last[i] = section.rows
    end
    for i = #m.sections + 1, #last do last[i] = nil end
    panel.drawnRows = last
    return same
end

function RL.Fill(panel, m, keep)
    local list = panel.list
    panel.single = m.single
    local items = Items(panel, m)
    local same = SameRefs(panel, m)
    if keep and same and list:Refill(items) then return end
    local hovered = false
    RL.ForEachRow(panel, function(row) hovered = hovered or row.hover end)
    list:SetItems(items, { keep = keep })
    if not hovered then return end
    RL.ForEachRow(panel, function(row)
        if row.teachTool:IsShown() and row.teachTool:IsMouseOver() then return Enter(row.teachTool) end
        Enter(row)
    end)
end

function RL.ItemInfo(panel, itemID)
    RL.ForEachRow(panel, function(row)
        if row.teachTool.item == itemID then D.TeachTool.Set(row.teachTool, itemID) end
        if row.unrated and row.item == itemID then FillRow(row, row.shown, row.single) end
    end)
end
