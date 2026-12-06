local _, ns = ...
local UI = ns.UI

local L = ns.RepFinderLogic
local R = ns.RepFinder or {}
ns.RepFinder = R
R.UI = R.UI or {}

local MIN, MAX, PAD = 150, 220, 24

local function FilterText(key)
    local filters = L.OVERVIEW_FILTERS
    for _, f in ipairs(filters) do
        if f.key == key then return f.text end
    end
    return filters[1].text
end

local function Widest(b)
    local widest = 0
    for _, f in ipairs(L.OVERVIEW_FILTERS) do
        b.measure:SetText("Show: " .. f.text)
        widest = math.max(widest, UI.TextWidth(b.measure))
    end
    return widest
end

local function Fit(b)
    local label = b:GetFontString()
    if label then R.UI.Style.MatchFont(b.measure, label) end
    local width = math.max(MIN, math.min(MAX, Widest(b) + PAD))
    b:SetWidth(width)
    if not label then return end
    label:SetJustifyH("CENTER")
    label:SetWidth(math.min(UI.TextWidth(label), width - PAD))
    label:ClearAllPoints()
    label:SetPoint("CENTER", b, "CENTER", 0, 0)
end

function R.UI.FilterButton(parent, handlers)
    local b
    b = R.UI.Style.Button(parent, { text = "Show: All", width = MIN, template = "UIMenuButtonStretchTemplate",
        onClick = function(self) b:Open(self) end })
    local label = b:GetFontString()
    if label then label:SetWordWrap(false) end
    b.measure = R.UI.Style.Text(b, "body")
    b.measure:Hide()
    b:HookScript("OnEnter", function(self)
        UI.ShowLinesTooltip(self, { { left = "Show", gold = true }, { left = FilterText(self.filterKey), grey = true } })
    end)

    function b:Open(anchor)
        local items = {}
        for _, f in ipairs(L.OVERVIEW_FILTERS) do
            items[#items + 1] = { text = f.text, isActive = f.key == self.filterKey,
                onClick = function() R.UI.Call(handlers, "onFilter", f.key) end }
        end
        UI.DropdownMenu(anchor, items)
    end

    function b:SetState(filterKey)
        self.filterKey = filterKey or "all"
        self:SetText("Show: " .. FilterText(self.filterKey))
        Fit(self)
    end

    UI.OnLooksChanged(function() if b.filterKey then Fit(b) end end)
    return b
end
