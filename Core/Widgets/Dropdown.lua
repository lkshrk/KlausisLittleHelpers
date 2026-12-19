local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local INSET = 6
local ARROW = UI.Layout.SMALL_ICON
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
    local face = CreateFrame("Button", nil, row.face)
    face:SetPoint("LEFT", row.face, "LEFT", 0, 0)
    face:SetSize(K.CONTROL_W, K.FACE_H)
    if face.SetMotionScriptsWhileDisabled then face:SetMotionScriptsWhileDisabled(true) end
    K.Surface(face)
    local arrow = face:CreateTexture(nil, "OVERLAY")
    arrow:SetPoint("RIGHT", face, "RIGHT", -INSET, 0)
    local text = UI.Style.Text(face, "body", "white")
    text:SetPoint("LEFT", face, "LEFT", INSET, 0)
    text:SetWordWrap(false)
    local room = K.CONTROL_W - INSET - ARROW - INSET - INSET
    UI.SkinReplaces(face, arrow)
    UI.SkinDropdown(face)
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
        local own = not UI.IsSkinBordered(face)
        arrow:SetShown(UI.Textures.ApplyOrDot(arrow, "dropdownArrow", ARROW) and own)
        arrow:SetAlpha(UI.IDLE_ALPHA)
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
    face:SetScript("OnEnter", function()
        if not w:Live() then return end
        arrow:SetAlpha(1)
    end)
    face:SetScript("OnLeave", function()
        arrow:SetAlpha(UI.IDLE_ALPHA)
    end)
    K.RowHover(row, face)
    face:HookScript("OnEnter", function()
        if UI.IsSkinBordered(face) then row.wash:Hide() end
    end)
    UI.OnLooksChanged(w)
    return K.Finish(w)
end
