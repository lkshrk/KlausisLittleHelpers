local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local MIN_W = 150

local function KeyOrder(a, b)
    local na, nb = tonumber(a), tonumber(b)
    if na and nb then return na < nb end
    return tostring(a) < tostring(b)
end

local function Choices(opts)
    local values = K.Resolve(opts.values) or {}
    local order = K.Resolve(opts.sorting)
    if type(order) ~= "table" then
        order = {}
        for key in pairs(values) do order[#order + 1] = key end
        table.sort(order, KeyOrder)
    end
    local list = {}
    for _, key in ipairs(order) do
        if values[key] ~= nil then list[#list + 1] = { key = key, text = tostring(values[key]) } end
    end
    return list
end

function W.Dropdown(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(K.ROW_H)
    local w = K.New(opts, frame, K.ROW_H)
    local button = UI.FilterButton(frame, {
        label = "", min = MIN_W, arrow = true, strict = true,
        choices = function() return Choices(w.opts) end,
        onPick = function(key) w:Commit(key) end,
        detail = function() return K.Desc(w.opts) end,
    })
    button:SetPoint("LEFT", frame, "LEFT", 0, 0)
    w.button, w.text = button, button:GetFontString()

    function button:Open(anchor)
        if not w.enabled then return end
        local menuOpts, items = w.opts, {}
        for _, c in ipairs(Choices(menuOpts)) do
            items[#items + 1] = { text = c.text, isActive = c.key == self.filterKey,
                onClick = function() w:Commit(c.key, menuOpts) end }
        end
        if #items > 0 or UI.IsMenuOpen(anchor) then UI.DropdownMenu(anchor, items) end
    end

    function w:Layout(width)
        button.minWidth, button.maxWidth = math.min(MIN_W, width), width
    end

    function w:LabelCut()
        return button:Needed() > self.width + 0.5
    end

    function w:Refresh()
        button.label = K.Label(self.opts)
        button:SetState(self.opts.get and self.opts.get())
    end

    function w:Paint()
        K.Paint(self)
        button:SetActive(self.enabled)
    end

    return K.Finish(w)
end
