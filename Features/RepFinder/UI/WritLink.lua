local _, ns = ...

local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local DETAIL = "Writ & Crate Planner: the cheapest writs and crates for this reputation."

function R.UI.WritLink(parent)
    local b = R.UI.Style.Button(parent, { text = "Plan writs", width = R.UI.Layout.VIEW_WIDTH, template = "UIMenuButtonStretchTemplate",
        tooltip = function() return { { left = "Plan writs", gold = true }, { left = DETAIL, grey = true } } end,
        onClick = function() ns.WritPlanner.OpenWindow(true) end })
    local label = b:GetFontString()
    if label then label:SetWordWrap(false) end

    function b:Refresh(fm)
        local on = fm ~= nil and not fm.currency and fm.faction.group == "writs"
            and ns.IsRunning("WritCratePlanner") and ns.WritPlanner and ns.WritPlanner.OpenWindow ~= nil
        self:SetShown(on)
    end

    return b
end
