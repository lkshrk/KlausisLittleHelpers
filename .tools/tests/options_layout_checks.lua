local C = {}

local CLIP_PAD = 2

local function X(p) return p.widget.frame.points[1][4] - CLIP_PAD end
local function Top(p) return -p.widget.frame.points[1][5] end
C.X, C.Top = X, Top

C.Kinds = { "row-x", "face-x", "face-width", "label-x", "cell-columns", "cell-x", "cell-width", "header-x", "header-title-x",
    "text-x", "title-x", "row-height", "pitch", "row-top" }

function C.Problems(Win, ns)
    local K, L = ns.Widgets.Kit, ns.UI.Layout
    local out = {}
    local function Add(kind, name) out[#out + 1] = kind .. ": " .. name end
    local cells = { [3] = K.CellWidth(Win.contentWidth, 3), [2] = K.CellWidth(Win.contentWidth, 2) }
    local prev
    for _, p in ipairs(Win.placed) do
        local control = p.control
        local class, name = control.class, tostring(control.key)
        if class == "field" or class == "input" or class == "list" then
            local face = p.widget.row.face
            if X(p) ~= 0 then Add("row-x", name) end
            if face.points[1][4] ~= K.CONTROL_X then Add("face-x", name) end
            if face.width ~= K.CONTROL_W then Add("face-width", name) end
            if p.widget.row.label.points[1][4] ~= L.LABEL_X then Add("label-x", name) end
        elseif class == "toggle" or class == "action" then
            local cell = cells[p.cell.columns]
            if not cell then
                Add("cell-columns", name)
            else
                if X(p) ~= L.LABEL_X + (p.cell.col - 1) * (cell + L.GROUP_GAP) then Add("cell-x", name) end
                if p.widget.frame.width ~= cell then Add("cell-width", name) end
            end
        elseif control.kind == "header" then
            if X(p) ~= 0 then Add("header-x", name) end
            if p.widget.label.points[1][4] ~= L.LABEL_X then Add("header-title-x", name) end
        elseif control.kind == "description" and X(p) ~= L.LABEL_X then
            Add("text-x", name)
        end
        local height = class == "list" and p.widget:Height() or K.ROW_H
        if (class or control.kind == "header") and p.widget.frame.height ~= height then Add("row-height", name) end
        local prevHeight = prev and prev.control.class == "list" and prev.widget:Height() or K.ROW_H
        if class and prev and prev.cell.row + 1 == p.cell.row and Top(p) - Top(prev) ~= prevHeight + L.ROW_GAP then
            Add("pitch", name)
        end
        if class and prev and prev.cell.row == p.cell.row and Top(p) ~= Top(prev) then Add("row-top", name) end
        prev = class and p or nil
    end
    if Win.title.points[1][4] - CLIP_PAD ~= L.LABEL_X then out[#out + 1] = "title-x: page title" end
    return out
end

function C.Cut(Win, ns)
    local K, UI = ns.Widgets.Kit, ns.UI
    local out = {}
    for _, p in ipairs(Win.placed) do
        local w, class = p.widget, p.control.class
        local cut
        if class == "field" or class == "input" or class == "list" then cut = UI.IsCut(w.row.label, K.LABEL_W)
        elseif class == "toggle" or class == "action" or p.control.kind == "header" then cut = w.label and UI.IsCut(w.label) end
        if cut then out[#out + 1] = "cut: " .. tostring(p.control.key) end
    end
    return out
end

local STRETCH = "UIMenuButtonStretchTemplate"

local function Subtree(p, W, fn)
    fn(p.widget.frame, tostring(p.control.key))
    W.Each(p.widget.frame, function(o, path) fn(o, tostring(p.control.key) .. path) end, "")
end

local function Arrows(face, W)
    local n = 0
    W.Each(face, function(o)
        if o.kind == "Texture" and (o.file or o.atlas) and W.Visible(o, face) then n = n + 1 end
    end)
    return n
end

local function Hover(w, control)
    if w.row then return w.row end
    if w.hit then return w.hit end
    if control.class == "action" then return w.button end
    if control.kind == "header" then return w.frame end
end

local function Tooltip(ns, region)
    local UI, lines = ns.UI, nil
    local shown = UI.ShowLinesTooltip
    UI.ShowLinesTooltip = function(_, l) lines = l end
    local good, err = pcall(function()
        region.scripts.OnEnter(region)
        if region.scripts.OnLeave then region.scripts.OnLeave(region) end
    end)
    UI.ShowLinesTooltip = shown
    if not good then error(err, 0) end
    return lines
end

C.Design = {}

function C.Design.stretch(Win, ns, W)
    local out = {}
    for _, p in ipairs(Win.placed) do
        Subtree(p, W, function(o, where)
            if o.template == STRETCH and o.height ~= ns.Widgets.Kit.FACE_H then out[#out + 1] = "stretch: " .. where .. " at " .. tostring(o.height) end
        end)
    end
    return out
end

function C.Design.wash(Win, ns, W)
    local UI, out = ns.UI, {}
    local function Judge(name, region, wash, enabled)
        region.scripts.OnEnter(region)
        if enabled then
            local c = wash.colorTexture
            if not wash.shown then out[#out + 1] = "wash: " .. name .. " no wash on hover" end
            if not c or c[1] ~= 1 or c[2] ~= 1 or c[3] ~= 1 or not W.Near(c[4], UI.HOVER_ALPHA) then
                out[#out + 1] = "wash: " .. name .. " colour " .. tostring(c and c[4])
            end
        elseif wash.shown then
            out[#out + 1] = "wash: " .. name .. " washes while disabled"
        end
        region.scripts.OnLeave(region)
        if wash.shown then out[#out + 1] = "wash: " .. name .. " stays after leave" end
    end
    for _, p in ipairs(Win.placed) do
        local w, name = p.widget, tostring(p.control.key)
        if w.row and w.row.scripts.OnEnter then
            Judge(name, w.row, w.row.wash, w.row.enabled)
        elseif w.hit and w.wash and w.hit.scripts.OnEnter then
            Judge(name, w.hit, w.wash, w.enabled and not w.dim)
        end
    end
    return out
end

local function AlphaProblems(root, name, UI, W, out)
    local scale = { 0, 1, UI.HOVER_ALPHA, UI.RULE_ALPHA, UI.IDLE_ALPHA, UI.DISABLED_ALPHA, UI.TILE_ALPHA, UI.SELECTED_ALPHA,
        UI.TRACK_ALPHA }
    local function OnScale(a)
        for _, v in ipairs(scale) do if W.Near(a, v) then return true end end
        return false
    end
    local function One(o, where)
        if o.skin then return end
        if o.alpha ~= nil and not OnScale(o.alpha) then out[#out + 1] = "alpha-frame: " .. where .. " " .. o.alpha end
        local c = o.colorTexture
        if c and not OnScale(c[4]) then out[#out + 1] = "alpha-colour: " .. where .. " " .. tostring(c[4]) end
    end
    One(root, name)
    W.Each(root, function(o, path) One(o, name .. path) end, "")
end

function C.Design.alpha(Win, ns, W)
    local out = {}
    for _, p in ipairs(Win.placed) do AlphaProblems(p.widget.frame, tostring(p.control.key), ns.UI, W, out) end
    return out
end

function C.Design.menu(Win, ns, W)
    local out = {}
    for _, p in ipairs(Win.placed) do
        local face = p.widget.button
        if face and p.widget.arrow and ns.UI.IsMenuOpen(face) then
            local found
            W.Each(UIParent, function(o) if o.owner == face then found = o end end, "")
            if not found then
                out[#out + 1] = "menu: " .. tostring(p.control.key) .. " is open but no menu frame found"
            else
                AlphaProblems(found, "menu", ns.UI, W, out)
            end
        end
    end
    return out
end

function C.Design.slider(Win, ns)
    local K, out = ns.Widgets.Kit, {}
    for _, p in ipairs(Win.placed) do
        local w = p.widget
        if w.slider and (w.slider.width ~= K.TRACK_W or w.valueText.width ~= K.VALUE_W) then
            out[#out + 1] = "slider: " .. tostring(p.control.key) .. " track " .. tostring(w.slider.width) .. " box " .. tostring(w.valueText.width)
        end
    end
    return out
end

function C.Design.arrow(Win, ns, W)
    local out = {}
    for _, p in ipairs(Win.placed) do
        local face = p.widget.button
        if face and p.control.class == "field" and p.widget.arrow then
            local n, name = Arrows(face, W), tostring(p.control.key)
            if n ~= 1 then out[#out + 1] = "arrow: " .. name .. " shows " .. n .. " arrows" end
        end
    end
    return out
end

function C.Design.tip(Win, ns)
    local K, UI, out = ns.Widgets.Kit, ns.UI, {}
    for _, p in ipairs(Win.placed) do
        local w, control = p.widget, p.control
        local label = w.label
        local cut
        if control.class == "field" or control.class == "input" or control.class == "list" then cut = UI.IsCut(label, K.LABEL_W)
        elseif label and (control.class or control.kind == "header") then cut = UI.IsCut(label) end
        local region = cut and Hover(w, control)
        if region and region.scripts.OnEnter then
            local full, found = label:GetText() or "", false
            for _, line in ipairs(Tooltip(ns, region) or {}) do
                if line.left == full then found = true end
            end
            if not found then out[#out + 1] = "tip: " .. tostring(control.key) .. " cut label without its full text in the tooltip" end
        end
    end
    return out
end

local function Lit(region, washes, W)
    local n = 0
    for _, wash in ipairs(washes) do
        if wash.shown and W.Visible(wash) then n = n + 1 end
    end
    for _, o in ipairs(region.children or {}) do
        local c = o.colorTexture
        if o.kind == "Texture" and o.layer == "HIGHLIGHT" and W.Visible(o, region) and o.alpha ~= 0
            and (o.file or o.atlas or (c and c[4] > 0)) then n = n + 1 end
    end
    return n
end

local function Pointed(region, washes, W)
    region.mouseOver = true
    region.scripts.OnEnter(region)
    local n = Lit(region, washes, W)
    region.scripts.OnLeave(region)
    region.mouseOver = false
    return n
end

function C.Design.hover(Win, ns, W)
    local out = {}
    for _, p in ipairs(Win.placed) do
        local w, name = p.widget, tostring(p.control.key)
        local want = w:Live() and 1 or 0
        local function Judge(region, where, washes)
            local n = Pointed(region, washes, W)
            if n ~= want then out[#out + 1] = "hover: " .. name .. where .. " shows " .. n .. " hovers, not " .. want end
        end
        if w.row and w.row.scripts.OnEnter then
            Judge(w.row, "", { w.row.wash })
            for _, key in ipairs({ "button", "slider", "valueText", "box" }) do
                local part = rawget(w, key)
                if part and part.mouse ~= false and part.scripts.OnEnter then Judge(part, " (" .. key .. ")", { w.row.wash }) end
            end
        elseif w.hit and w.wash and w.hit.scripts.OnEnter then
            Judge(w.hit, "", { w.wash })
        end
    end
    return out
end

C.Design.order = { "stretch", "wash", "hover", "alpha", "menu", "slider", "arrow", "tip" }

return C
