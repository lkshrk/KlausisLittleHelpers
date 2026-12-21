local _, ns = ...
local UI = ns.UI

local D = ns.CraftDemand
local Teach = {}
D.TeachTool = Teach

local SIZE = 16
local PLAIN = { 1, 1, 1 }
local ONE, MANY, NONE = "Ctrl+click: mark on the map.", "Ctrl+click: choose a source to mark.", "No map location known."

local function Points(tool)
    if not tool.item then return nil end
    local ok, points = pcall(ns.ItemSources.Points, tool.item)
    return ok and type(points) == "table" and points or nil
end

local function Title(tool, point)
    local name = D.Tsm.ItemName(tool.item)
    return name and ("%s (%s)"):format(point.name, name) or point.name
end

local function Target(tool, point)
    return { mapID = point.mapID, x = point.x, y = point.y, title = Title(tool, point) }
end

function Teach.Hint(tool, lines)
    local points = Points(tool)
    if not points then return lines end
    if #points == 0 then
        lines[#lines + 1] = { NONE, "grey" }
        return lines
    end
    lines[#lines + 1] = { #points == 1 and ONE or MANY, "grey" }
    if type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() then lines[#lines + 1] = { "Runs after combat.", "grey" } end
    return lines
end

function Teach.Lines(tool)
    local lines = {}
    for i, line in ipairs(ns.ItemSources.Lines(tool.item)) do lines[i] = line end
    return Teach.Hint(tool, lines)
end

function Teach.Tip(tool)
    if tool.item then UI.ShowItemTooltip(tool, tool.item, Teach.Lines(tool)) end
end

local function Mark(tool, point)
    local target = Target(tool, point)
    ns.Waypoints.Show(target, target.title, { deferKey = "KLH_CraftSource" })
end

local function Ctrl()
    return type(_G.IsControlKeyDown) == "function" and ns.Plain.Flag(_G.IsControlKeyDown())
end

function Teach.Click(tool)
    if not Ctrl() then return false end
    local Wp = ns.Waypoints
    local points = Wp and Points(tool)
    if not points or #points == 0 then return false end
    if #points == 1 then
        Mark(tool, points[1])
        return true
    end
    local items, targets = {}, {}
    for i, point in ipairs(points) do
        items[i] = { text = point.text, onClick = function() Mark(tool, point) end }
        targets[i] = Target(tool, point)
    end
    if Wp.Can("marks") then
        items[#items + 1] = { divider = true }
        items[#items + 1] = { text = "Mark all", onClick = function() Wp.AddAll(targets, "KLH_CraftSources_" .. tool.item) end }
    end
    Teach.menuOwner = tool
    UI.DropdownMenu(tool, items)
    return true
end

function Teach.CloseMenu()
    local owner = Teach.menuOwner
    Teach.menuOwner = nil
    if owner and UI.IsMenuOpen(owner) then UI.CloseMenus() end
end

function Teach.Set(tool, item)
    tool.item = item
    if not item then return end
    local file = D.Tsm.ItemIcon(item)
    if file then tool:SetIconFile(file) else tool:SetIcon("itemUnknown") end
end

function Teach.Create(row)
    local tool = UI.IconButton(row, { icon = "itemUnknown", size = SIZE, iconSize = SIZE, color = PLAIN, idleAlpha = UI.IDLE_ALPHA, onClick = Teach.Click })
    tool:HookScript("OnEnter", Teach.Tip)
    return tool
end
