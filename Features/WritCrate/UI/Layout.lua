local _, ns = ...

ns.WritPage = ns.WritPage or {}
local WP = ns.WritPage
WP.UI = WP.UI or {}

local FIXED = { COLUMN_W = 378, COLUMN_GAP = 16, LINE_PAD = 2 }
local SHARED = { OPTION_H = "HEADER_H", INDENT = "LABEL_X" }

local measure

function WP.UI.Columns(entries)
    if not measure then
        measure = ns.UI.Style.Text(UIParent, "body")
        measure:Hide()
    end
    local rightW, extraW = 0, 0
    for _, entry in ipairs(entries or {}) do
        measure:SetText(entry.right or "")
        rightW = math.max(rightW, ns.UI.TextWidth(measure))
        measure:SetText(entry.extra or "")
        extraW = math.max(extraW, ns.UI.TextWidth(measure))
    end
    return rightW, extraW
end

WP.UI.Layout = setmetatable({}, {
    __index = function(_, key)
        if FIXED[key] then return FIXED[key] end
        return SHARED[key] and ns.UI.Layout[SHARED[key]] or nil
    end,
})
