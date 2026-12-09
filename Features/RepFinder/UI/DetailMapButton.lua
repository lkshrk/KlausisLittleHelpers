local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local SIZE, ICON_SIZE = 20, 14

local function Minutes(seconds)
    if seconds < 60 then return "<1 min" end
    return math.ceil(seconds / 60) .. " min"
end

local function TargetLine(rec)
    local npc = rec and R.MapNpc(rec)
    if not (npc and npc.name) then return nil end
    local t
    if not rec.inProgress then
        if npc == rec.giver then t = tonumber(rec.time) elseif npc == rec.dropFrom then t = tonumber(rec.dropTime) end
    end
    local name = R.UI.Style.NpcText(npc)
    if t and t >= 0 and t < math.huge then return ("%s, %s away"):format(name, Minutes(t)) end
    return name
end

local function TipLines(rec)
    if not R.CanShowOnMap(rec) then return { "No map location known." } end
    local lines = { TargetLine(rec) }
    if not ns.Waypoints.Provider() then lines[#lines + 1] = "No waypoint addon: the map opens without a marker." end
    if InCombatLockdown() then lines[#lines + 1] = "Runs after combat." end
    return lines
end

function R.UI.DetailMapButton(page, handlers)
    local b = UI.IconButton(page, { icon = "mapPin", dot = true, size = SIZE, iconSize = ICON_SIZE, idleAlpha = UI.IDLE_ALPHA,
        onClick = function()
            local rec = page.rec
            if R.CanShowOnMap(rec) and handlers.onMap then handlers.onMap(rec) end
        end })
    UI.OnLooksChanged(function() b:SetIcon("mapPin") end)
    b:HookScript("OnEnter", function(self)
        local lines = { { left = "Mark on the map", gold = true } }
        for _, text in ipairs(TipLines(page.rec)) do lines[#lines + 1] = { left = text, grey = true } end
        UI.ShowLinesTooltip(self, lines)
    end)
    function b:Update(rec)
        self:SetActive(R.CanShowOnMap(rec))
    end
    page.mapButton = b
    return b
end
