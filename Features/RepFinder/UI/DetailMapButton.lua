local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local SIZE, ICON_SIZE = 20, 14

local function TipLines(rec)
    local npc = R.MapNpc(rec)
    local point, title = R.MapTarget(rec)
    local time
    if npc and not rec.inProgress then
        if npc == rec.giver then time = rec.time elseif npc == rec.dropFrom then time = rec.dropTime end
    end
    return UI.PinTooltip(title or (npc and npc.name) or "Map location", point, time)
end

function R.UI.DetailMapButton(page, handlers)
    local b = UI.IconButton(page, { icon = "mapPin", dot = true, size = SIZE, iconSize = ICON_SIZE, idleAlpha = UI.IDLE_ALPHA,
        onClick = function()
            local rec = page.rec
            if R.CanShowOnMap(rec) and handlers.onMap then handlers.onMap(rec) end
        end })
    UI.OnLooksChanged(function() b:SetIcon("mapPin") end)
    b:HookScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, TipLines(page.rec))
    end)
    function b:Update(rec)
        self:SetActive(R.CanShowOnMap(rec))
    end
    page.mapButton = b
    return b
end
