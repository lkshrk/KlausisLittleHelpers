local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local PLACEHOLDER = "Choose..."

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
    local w
    local row = K.Row(parent, { reason = function() return w:Reason() end })
    w = K.New(opts, row, K.ROW_H)
    local face = K.DropdownFace(row.face, K.CONTROL_W)
    face:SetPoint("LEFT", row.face, "LEFT", 0, 0)
    local arrow, text, room = face.arrow, face.text, face.room
    w.row, w.label, w.button, w.text, w.arrow = row, row.label, face, text, arrow

    local function Current()
        local value = w.opts.get and w.opts.get()
        for _, c in ipairs(Choices(w.opts)) do
            if c.key == value then return c end
        end
    end

    row:SetTip(function()
        local lines = K.TipLines(w.opts)
        if UI.IsCut(text, room) then lines[#lines + 1] = { left = text:GetText() } end
        return lines
    end)

    function w:Refresh()
        row.label:SetText(K.Label(self.opts))
        local current = Current()
        self.value = current and current.key
        text:SetText(current and current.text or PLACEHOLDER)
        UI.Style.SetColor(text, current and "white" or "grey")
        text:SetWidth(math.max(1, math.min(UI.TextWidth(text), room)))
    end

    function w:Paint()
        K.Paint(self)
        face:SetEnabled(self:Live())
        K.MouseWhileLive(self, face)
        face:PaintArrow()
    end

    face:SetScript("OnClick", function(self)
        if not w:Live() then return end
        local menuOpts, items = w.opts, {}
        for _, c in ipairs(Choices(menuOpts)) do
            items[#items + 1] = { text = c.text, isActive = c.key == w.value,
                onClick = function() w:Commit(c.key, menuOpts) end }
        end
        if #items > 0 or UI.IsMenuOpen(self) then UI.DropdownMenu(self, items) end
    end)
    K.RowHover(row, face)
    face:HookScript("OnEnter", function()
        if UI.IsSkinBordered(face) then row.wash:Hide() end
    end)
    UI.OnLooksChanged(w)
    return K.Finish(w)
end
