local _, ns = ...
local UI = ns.UI
local W, K = ns.Widgets, ns.Widgets.Kit

local REMOVE_SIZE = 16
local FULL_W = K.CONTROL_W + K.GAP + K.BUTTON_W

function W.List(parent, opts)
    local frame = CreateFrame("Frame", nil, parent)
    local w = K.New(opts, frame, K.ROW_H)
    local row = K.Row(frame, { reason = function() return w:Reason() end })
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    local box = K.EditBox(row.face)
    box:SetPoint("LEFT", row.face, "LEFT", 0, 0)
    local modes = w.opts.modes
    local picked = modes and modes[1] and modes[1].value
    local function ModeText(value)
        for _, m in ipairs(modes or {}) do
            if m.value == value then return m.text end
        end
        return tostring(value)
    end
    local function NextMode(value)
        for i, m in ipairs(modes) do
            if m.value == value then return modes[i % #modes + 1].value end
        end
        return modes[1].value
    end
    box:SetWidth(modes and (K.CONTROL_W - K.BUTTON_W - K.GAP) or K.CONTROL_W)
    box:SetTextInsets(K.INSET, K.INSET, 0, 0)
    local rows = {}
    w.row, w.label, w.box, w.editBox, w.rows = row, row.label, box, box, rows

    local draft = K.Draft(w, box, function() return "" end)

    local function Add()
        if not w:Live() then return end
        local text = ns.Trim(box:GetText())
        if text == "" then return end
        if w.opts.add and w.opts.add(text, picked) then
            draft.Clear()
            box:SetText("")
            box:ClearFocus()
            w:Refresh()
        else
            box:HighlightText()
        end
    end

    w.addButton = UI.Style.Button(row.face, { text = "Add", width = K.BUTTON_W, template = "UIMenuButtonStretchTemplate", onClick = Add })
    w.addButton:SetPoint("LEFT", box, "RIGHT", modes and (K.GAP + K.BUTTON_W + K.GAP) or K.GAP, 0)

    if modes then
        local pick = K.DropdownFace(row.face, K.BUTTON_W)
        pick.text:SetText(ModeText(picked))
        pick:SetScript("OnClick", function(self)
            if not w:Live() then return end
            local items = {}
            for _, m in ipairs(modes) do
                items[#items + 1] = { text = m.text, isActive = m.value == picked,
                    onClick = function() picked = m.value; self.text:SetText(m.text) end }
            end
            UI.DropdownMenu(self, items)
        end)
        pick:SetPoint("LEFT", box, "RIGHT", K.GAP, 0)
        w.modeButton = pick
    end

    local function NewEntry(i)
        local e = CreateFrame("Frame", nil, frame)
        e:SetSize(FULL_W, K.ROW_H)
        e:SetPoint("TOPLEFT", frame, "TOPLEFT", K.CONTROL_X, -i * K.ROW_H)
        e:EnableMouse(true)
        local room = K.CONTROL_W - K.INSET - (modes and K.BUTTON_W + K.GAP or 0)
        e.text = UI.Style.Text(e, "body", "white")
        e.text:SetPoint("LEFT", e, "LEFT", K.INSET, 0)
        e.text:SetWidth(room)
        e.text:SetWordWrap(false)
        if modes then
            e.tag = CreateFrame("Frame", nil, e)
            e.tag:SetSize(K.BUTTON_W, K.ROW_H)
            e.tag:SetPoint("LEFT", e, "LEFT", K.CONTROL_W - K.BUTTON_W, 0)
            e.tag:EnableMouse(w.opts.setMode ~= nil)
            e.tag.text = UI.Style.Text(e.tag, "small", "grey")
            e.tag.text:SetPoint("CENTER", e.tag, "CENTER", 0, 0)
            e.tag:SetScript("OnMouseUp", function()
                if not w:Live() or not e.entry or not w.opts.setMode then return end
                if w.opts.setMode(e.entry, NextMode(e.mode), e.mode) then w:Refresh() end
            end)
        end
        e.remove = UI.IconButton(e, { icon = "close", size = REMOVE_SIZE, idleAlpha = UI.IDLE_ALPHA, tooltip = "Remove",
            onClick = function()
                if not w:Live() or not e.entry then return end
                if w.opts.remove and w.opts.remove(e.entry, e.mode) then w:Refresh() end
            end })
        e.remove:SetPoint("CENTER", e, "LEFT", FULL_W - K.BUTTON_W / 2, 0)
        e:SetScript("OnEnter", function(self)
            if UI.IsCut(e.text, room) then UI.ShowLinesTooltip(self, { { left = e.entry } }) end
        end)
        e:SetScript("OnLeave", function() UI.HideTooltip() end)
        rows[i] = e
        return e
    end

    row:SetTip(function() return K.TipLines(w.opts) end)

    function w:Layout(width)
        K.Layout(self, width)
        row:SetWidth(width)
    end

    function w:Refresh()
        self.label:SetText(K.Label(self.opts))
        local items = self.opts.items and self.opts.items() or {}
        local n = 0
        for _, item in ipairs(items) do
            if type(item) ~= "table" then item = { text = item } end
            n = n + 1
            local e = rows[n] or NewEntry(n)
            e.entry, e.mode = tostring(item.text), item.mode
            if modes then e.tag.text:SetText(ModeText(e.mode)) end
            e.text:SetText(e.entry)
            e:Show()
        end
        for i = n + 1, #rows do
            rows[i].entry = nil
            rows[i]:Hide()
        end
        self.height = K.ROW_H * (1 + n)
        frame:SetHeight(self.height)
        local key = draft.Key()
        if key ~= self.shownKey or not box:HasFocus() then box:SetText(draft.Get() or "") end
        self.shownKey = key
        self:Paint()
    end

    function w:Paint()
        K.Paint(self)
        local live = self:Live()
        box:SetEnabled(live)
        w.addButton:SetActive(live)
        if w.modeButton then
            w.modeButton:SetEnabled(live)
            w.modeButton:PaintArrow()
            K.MouseWhileLive(self, w.modeButton)
        end
        K.MouseWhileLive(self, box)
        for _, e in ipairs(rows) do
            e:SetAlpha(self:Alpha())
            e.remove:SetActive(live)
        end
        if not live then box:ClearFocus() end
    end

    box:SetScript("OnEnterPressed", Add)
    box:SetScript("OnEscapePressed", function(self)
        draft.Clear()
        self:SetText("")
        self:ClearFocus()
    end)
    K.RowHover(row, box)
    return K.Finish(w)
end
