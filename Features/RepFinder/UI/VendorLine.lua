local _, ns = ...
local UI = ns.UI

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local HEIGHT, PIN = 20, 16

local function Text(vendor)
    if vendor.npc then return R.UI.Style.NpcText(vendor.npc) end
    return vendor.name
end

local function TipLines(vendor)
    local lines = { { left = "Mark on the map", gold = true } }
    if not R.CanShowVendorOnMap(vendor) then
        lines[#lines + 1] = { left = "No map location known.", grey = true }
        return lines
    end
    lines[#lines + 1] = { left = Text(vendor), grey = true }
    if not ns.Waypoints.Provider() then
        lines[#lines + 1] = { left = "No waypoint addon: the map opens without a marker.", grey = true }
    end
    if InCombatLockdown() then lines[#lines + 1] = { left = "Runs after combat.", grey = true } end
    return lines
end

function R.UI.VendorLine(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(HEIGHT)
    line.text = R.UI.Style.Text(line, "body", "white")
    line.text:SetPoint("LEFT", line, "LEFT", R.UI.Layout.LABEL_X, 0)
    line.text:SetWordWrap(false)
    line.pin = UI.IconButton(line, { icon = "mapPin", dot = true, size = PIN, iconSize = PIN, idleAlpha = UI.IDLE_ALPHA,
        tooltip = function() return line.vendor and TipLines(line.vendor) end,
        onClick = function()
            if line.vendor and R.CanShowVendorOnMap(line.vendor) then R.ShowVendorOnMap(line.vendor) end
        end })
    line.pin:SetPoint("LEFT", line.text, "RIGHT", R.UI.Layout.ROW_GAP, 0)
    UI.OnLooksChanged(function() line.pin:SetIcon("mapPin") end)
    function line:Set(vendor, width)
        self.vendor = vendor
        self:SetWidth(width)
        self.text:SetText(Text(vendor))
        self.text:SetWidth(0)
        local room = width - R.UI.Layout.LABEL_X - R.UI.Layout.ROW_GAP - PIN
        if UI.TextWidth(self.text) > room then self.text:SetWidth(room) end
        self.pin:SetActive(R.CanShowVendorOnMap(vendor))
    end
    return line
end
