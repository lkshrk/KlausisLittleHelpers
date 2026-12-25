local _, ns = ...
local UI = ns.UI

local CELL, GAP = 36, 4

local Grid = {}

local function Menu(grid, cell)
    local S, icon = ns.IconSearch, cell.klhIcon
    local items = { { text = S.Friendly(icon) or S.FileName(icon) or tostring(icon), title = true } }
    for _, entry in ipairs(S.Copies(icon)) do
        items[#items + 1] = { text = entry.text, disabled = entry.value == nil or nil,
            onClick = function() grid.onCopy(entry, icon) end }
    end
    UI.ContextMenu(cell, items)
end

local function Tip(cell)
    local lines = cell.klhIcon ~= nil and ns.IconSearch.TipLines(cell.klhIcon)
    if lines then UI.ShowLinesTooltip(cell, lines) else UI.HideTooltip() end
end

local function Setup(grid, cell)
    cell.klhKind = "iconCell"
    cell:SetSize(CELL, CELL)
    cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    cell.tex = cell:CreateTexture(nil, "ARTWORK")
    cell.tex:SetAllPoints(cell)
    cell.highlight = UI.HoverWash(cell)
    cell.mark = CreateFrame("Frame", nil, cell)
    cell.mark:SetAllPoints(cell)
    cell.mark.border = UI.Border(cell.mark, UI.Accent())
    cell:SetScript("OnClick", function(self, button)
        if self.klhIcon == nil then return end
        if button == "RightButton" then return Menu(grid, self) end
        grid.onCopy(ns.IconSearch.ClickCopy(self.klhIcon), self.klhIcon)
    end)
    cell:SetScript("OnEnter", Tip)
    cell:SetScript("OnLeave", function() UI.HideTooltip() end)
end

local function Init(grid, cell, icon)
    if cell.klhKind ~= "iconCell" then Setup(grid, cell) end
    cell.klhIcon = icon
    cell.tex:SetTexture(icon)
    UI.Textures.CropIcon(cell.tex)
    local r, g, b = UI.Accent()
    cell.mark.border:SetColor(r, g, b, 1)
    cell.mark:SetShown(icon ~= nil and icon == grid.selected)
    if cell:IsMouseOver() and _G.GameTooltip:IsOwned(cell) then Tip(cell) end
end

local Methods = {}

function Methods:SetIcons(list)
    self.box:SetDataProvider(_G.CreateDataProvider(list or {}))
    self.bar:Update()
end

function Methods:Count()
    return self.box:GetDataProviderSize()
end

function Methods:Selected(icon)
    self.selected = icon
    self.box:ForEachFrame(function(cell, data)
        if cell.mark then cell.mark:SetShown(icon ~= nil and data == icon) end
    end)
end

function Methods:OnLooksChanged()
    local r, g, b = UI.Accent()
    self.box:ForEachFrame(function(cell)
        if cell.mark then cell.mark.border:SetColor(r, g, b, 1) end
    end)
end

local function Layout(grid, width)
    local barW = UI.ScrollBar.WIDTH
    local stride = math.max(1, math.floor((width - barW + GAP) / (CELL + GAP)))
    local side = math.max(0, math.floor((width - barW - stride * CELL - (stride - 1) * GAP) / 2))
    local box = grid.box
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", grid, "TOPLEFT", side, 0)
    box:SetPoint("BOTTOMRIGHT", grid, "BOTTOMRIGHT", -(barW + side), 0)
    if grid.view:GetStride() ~= stride then
        grid.view:SetStride(stride)
        if grid.bar and box.FullUpdate then box:FullUpdate() end
    end
    grid.side = side
end

function Methods:SetRowWidth(width)
    self:SetWidth(width)
    Layout(self, width)
end

local function New(parent, width, height, onCopy)
    local grid = CreateFrame("Frame", nil, parent)
    grid:SetSize(width, height)
    for k, fn in pairs(Methods) do grid[k] = fn end
    grid.onCopy = onCopy or function() end
    local box = CreateFrame("Frame", nil, grid, "WowScrollBoxList")
    grid.box = box
    local view = _G.CreateScrollBoxListGridView(1, UI.Layout.GROUP_GAP, UI.Layout.GROUP_GAP, 0, 0, GAP, GAP)
    view:SetElementInitializer("Button", function(cell, icon) Init(grid, cell, icon) end)
    view:SetElementSize(CELL, CELL)
    grid.view = view
    Layout(grid, width)
    box:Init(view)
    grid.bar = UI.ScrollBar(grid, box)
    UI.OnLooksChanged(grid)
    return grid
end

Grid.CELL, Grid.GAP = CELL, GAP
ns.IconGrid = setmetatable(Grid, { __call = function(_, ...) return New(...) end })
