local NAMES = { "CreateFrame", "GameTooltip", "StaticPopupDialogs", "StaticPopup_Show", "UIParent", "EllesmereUI", "issecretvalue" }
local saved = {}
for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end

local NOOP = function() end
local Methods = {}
local function Obj(kind, parent)
    local o = { kind = kind, parent = parent, scripts = {}, points = {}, regions = {}, enabled = true, alpha = 1, text = "" }
    setmetatable(o, { __index = function(_, k)
        if k == "iconName" or k == "ring" then return nil end
        return Methods[k] or NOOP
    end })
    if kind == "EditBox" then o.caret = Obj("NativeCaret", o) end
    return o
end
function Methods:SetScript(name, fn)
    self.baseScripts = rawget(self, "baseScripts") or {}
    self.baseScripts[name] = fn
    local allHooks = rawget(self, "hooks")
    local hooks = allHooks and allHooks[name]
    self.scripts[name] = function(...)
        if fn then fn(...) end
        if hooks then for _, hook in ipairs(hooks) do hook(...) end end
    end
end
function Methods:GetScript(name) return self.scripts[name] end
function Methods:HookScript(name, fn)
    self.hooks = rawget(self, "hooks") or {}
    self.hooks[name] = self.hooks[name] or {}
    table.insert(self.hooks[name], fn)
    local baseScripts = rawget(self, "baseScripts")
    self:SetScript(name, baseScripts and baseScripts[name])
end
function Methods:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Methods:ClearAllPoints() self.points = {} end
function Methods:SetWidth(w) self.width = w end
function Methods:GetWidth() return self.width or 0 end
function Methods:SetHeight(h) self.height = h end
function Methods:GetHeight() return self.height or 0 end
function Methods:GetUnboundedStringWidth() return 5 * #tostring(rawget(self, "text") or "") end
function Methods:GetStringWidth() return math.min(self:GetUnboundedStringWidth(), rawget(self, "width") or math.huge) end
function Methods:IsShown() return rawget(self, "shown") ~= false end
function Methods:IsVisible()
    local f = self
    while f do
        if rawget(f, "shown") == false then return false end
        f = rawget(f, "parent")
    end
    return true
end
function Methods:GetFontString()
    if not rawget(self, "fontString") then
        self.fontString = Obj("FontString", self)
        self.fontString.text = self.text
    end
    return self.fontString
end
function Methods:SetSize(w, h) self.width, self.height = w, h end
function Methods:SetText(s)
    self.text = s
    if rawget(self, "fontString") then self.fontString.text = s end
end
function Methods:GetText() return self.text end
function Methods:SetTextInsets(...) self.insets = { ... }; self.insetCalls = (rawget(self, "insetCalls") or 0) + 1 end
function Methods:SetTextColor(r, g, b) self.color = { r, g, b } end
function Methods:SetVertexColor(r, g, b) self.color = { r, g, b } end
function Methods:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Methods:SetWordWrap(on) self.wrap = on end
function Methods:SetFontObject(obj) self.font = obj end
function Methods:SetFont(path, size) self.font = size end
function Methods:GetStringHeight() return self.text == "" and 0 or 12 * math.ceil(#self.text * 6 / math.max(self.width or 1, 1)) end
function Methods:SetAlpha(a) self.alpha = a end
function Methods:EnableMouse(on) self.mouse = on and true or false end
function Methods:EnableMouseWheel(on) self.mouseWheel = on and true or false end
function Methods:SetEnabled(on) self.enabled = on and true or false end
function Methods:IsEnabled() return self.enabled end
function Methods:SetChecked(on) self.checked = on end
function Methods:GetChecked() return self.checked end
function Methods:SetCheckedTexture(asset) self.checkedTex = Obj("Texture", self); self.checkedTex.file = asset end
function Methods:GetCheckedTexture() return self.checkedTex end
function Methods:SetThumbTexture(asset) self.thumb = Obj("Texture", self); self.thumb.file = asset end
function Methods:GetThumbTexture() return self.thumb end
function Methods:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
function Methods:SetValueStep(s) self.step = s end
function Methods:SetObeyStepOnDrag(on) self.obey = on end
function Methods:SetValue(v)
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v, false) end
end
function Methods:GetValue() return self.value end
function Methods:SetFocus() self.focused = true end
function Methods:HasFocus() return self.focused == true end
function Methods:Show() self.shown = true end
function Methods:Hide() self.shown = false end
function Methods:SetShown(on) self.shown = on and true or false end
function Methods:ClearFocus()
    if not self.focused then return end
    self.focused = false
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function Methods:GetRegions() return unpack(self.regions) end
function Methods:GetFrameLevel() local level, parent = rawget(self, "level"), rawget(self, "parent"); return level or (parent and parent:GetFrameLevel() + 1) or 0 end
function Methods:SetFrameLevel(level) self.level = level end
function Methods:CreateTexture() local t = Obj("Texture", self); self.regions[#self.regions + 1] = t; return t end
function Methods:CreateFontString() local t = Obj("FontString", self); return t end

local function Fire(frame, script, ...)
    local fn = frame.scripts[script]
    if fn then return fn(frame, ...) end
end

local tip = {}
local popups = {}

local ran, err = pcall(function()
    _G.CreateFrame = function(kind, _, parent, template)
        local o = Obj(kind, parent)
        o.template = template
        return o
    end
    _G.UIParent = nil
    _G.GameTooltip = setmetatable({}, { __index = function(_, k)
        if k == "SetOwner" then return function(_, owner) tip.owner, tip.lines, tip.shown = owner, {}, false end end
        if k == "AddLine" or k == "SetText" then return function(_, text) tip.lines[#tip.lines + 1] = text end end
        if k == "Show" then return function() tip.shown = true end end
        if k == "Hide" then return function() tip.shown = false end end
        if k == "GetHeight" then return function() return 10 end end
        return NOOP
    end })
    _G.StaticPopupDialogs = {}
    _G.StaticPopup_Show = function(which, text, _, data)
        popups[#popups + 1] = { which = which, text = text, data = data }
    end

    local registerSkin
    _G.EllesmereUI = { RegisterSkin = function(_, callback) registerSkin = callback end }
    addon("Core/Core.lua")
    addon("Core/UI.lua")
    addon("Core/Skin.lua")
    addon("Core/UI/Palette.lua")
    addon("Core/UI/Button.lua")
    addon("Core/UI/Style.lua")
    addon("Core/UI/Menu.lua")
    addon("Core/OptionsModel.lua")
    addon("Core/UI/WindowButton.lua")
    for _, f in ipairs({ "UI/Textures", "UI/IconButton", "UI/Confirm", "Widgets", "Widgets/Checkbox", "Widgets/Dropdown", "Widgets/Slider", "Widgets/Action", "Widgets/Input", "Widgets/List" }) do addon("Core/" .. f .. ".lua") end
    local W = ns.Widgets
    ok(W, "ns.Widgets exists")

    local function checkCaret(widget, label)
        local box = widget.editBox
        box:SetFocus()
        ok(box:HasFocus(), label .. " receives focus")
        eq(#box.regions, 5, label .. " has direct background regions without a custom caret")
        eq(box.caret.alpha, 1, label .. " retains native caret")
        eq(box.parent, widget.row.face, label .. " places edit box directly in the row's face")
        eq(box.height, W.Kit.FACE_H, label .. " box is a face tall")
    end
    local input = W.Input(Obj("Frame"), { get = function() return "text" end })
    local slider = W.Slider(Obj("Frame"), { get = function() return 5 end, range = {} })
    checkCaret(input, "input before skin registration")
    checkCaret(slider, "slider before skin registration")
    local checkbox = W.Checkbox(Obj("Frame"), { get = function() return true end })
    local disabledCheckbox = W.Checkbox(Obj("Frame"), { get = function() return true end })
    local disabledSlider = W.Slider(Obj("Frame"), { get = function() return 5 end, range = {} })
    disabledCheckbox:SetEnabled(false)
    disabledSlider:SetEnabled(false)
    local skinned = {}
    local header = W.Header(Obj("Frame"), { label = "Section" })
    local skinAccent, looksChanged = { 0.3, 0.4, 0.5 }, {}
    registerSkin({ GetAccentColor = function() return skinAccent[1], skinAccent[2], skinAccent[3] end,
        OnLooksChanged = function(fn) looksChanged[#looksChanged + 1] = fn end, EditBox = function(frame)
        skinned[#skinned + 1] = frame
        for _, region in ipairs({ frame:GetRegions() }) do region:SetAlpha(0) end
    end })
    local DIM = ns.UI.DISABLED_ALPHA
    for i, value in ipairs({ 0.3, 0.4, 0.5 }) do
        eq(checkbox.check.color[i], value, "late skin tints the check with the accent")
        eq(slider.thumb.color[i], value, "late skin repaints slider accent")
        eq(slider.fill.color[i], value, "and its filled part")
        eq(disabledSlider.thumb.color[i], value, "a disabled slider keeps the accent under its dimmed alpha")
    end
    eq(slider.track.color[4], ns.UI.TRACK_ALPHA, "the track is the accent at the track alpha"); eq(slider.fill.color[4], 1)
    eq(disabledCheckbox.frame.alpha, DIM, "a disabled checkbox dims as a whole"); eq(disabledSlider.row.face.alpha, DIM, "a disabled slider dims its face")
    eq(checkbox.frame.alpha, 1)
    skinAccent = { 0.7, 0.6, 0.2 }
    for _, fn in ipairs(looksChanged) do fn() end
    for i, value in ipairs({ 0.7, 0.6, 0.2 }) do
        eq(checkbox.check.color[i], value, "a looks change repaints the check")
        eq(slider.thumb.color[i], value, "a looks change repaints slider accent")
    end
    eq(header.label.color[1], 1); eq(header.label.color[2], 0.82, "a header is gold, not the accent")
    eq(skinned[1], input.editBox, "late skin receives input")
    eq(skinned[2], slider.editBox, "late skin receives slider input")
    checkCaret(input, "input after late skin registration")
    checkCaret(slider, "slider after late skin registration")
    local ready = W.Input(Obj("Frame"), { get = function() return "" end })
    eq(skinned[#skinned], ready.editBox, "ready skin receives input")
    checkCaret(ready, "input with skin ready")
    _G.EllesmereUI = nil
    addon("Core/Skin.lua")
    checkCaret(W.Input(Obj("Frame"), { get = function() return "" end }), "input without EUI")
    checkCaret(W.Slider(Obj("Frame"), { range = {} }), "slider without EUI")

    local menus = {}
    ns.UI.DropdownMenu = function(anchor, items) menus[#menus + 1] = { anchor = anchor, items = items } end
    ns.UI.IsMenuOpen = function() return false end

    local function Store(initial)
        local s = { value = initial, sets = {} }
        s.get = function() return s.value end
        s.set = function(v) s.sets[#s.sets + 1] = v; s.value = v end
        return s
    end

    local function TooltipShows(widget, text, msg, region)
        region = region or widget.frame
        Fire(region, "OnEnter")
        local found = false
        for _, line in ipairs(tip.lines or {}) do if line == text then found = true end end
        ok(tip.shown and found, msg)
        Fire(region, "OnLeave")
        eq(tip.shown, false, msg .. " (hidden on leave)")
    end

    local K = W.Kit
    for _, name in ipairs({ "Checkbox", "Dropdown", "Input", "Slider" }) do
        local w = W[name](Obj("Frame"), { label = name, get = function() return 1 end, values = {}, range = {} })
        local dimmed = w.row and w.row.face or w.frame
        w:SetEnabled(false); eq(dimmed.alpha, DIM, name .. " dims while disabled")
        w:SetEnabled(true); eq(dimmed.alpha, 1, name .. " is back at full alpha")
        w:SetDim(true); eq(dimmed.alpha, DIM, name .. " dims with its switched-off block")
        w:SetDim(false); eq(dimmed.alpha, 1)
        if w.row then
            eq(w.frame, w.row, name .. " is drawn on a settings row"); eq(w.frame.alpha, 1, "and the row stays opaque")
        end
    end

    for _, name in ipairs({ "Dropdown", "Slider", "Input" }) do
        local w = W[name](Obj("Frame"), { label = name, get = function() return 1 end, values = { [1] = "One" }, range = {} })
        w:SetWidth(600); w:Refresh()
        eq(w:Height(), K.ROW_H, name .. " is one 26 px row"); eq(w.frame.height, 26)
        eq(w.row.face.points[1][4], K.CONTROL_X, name .. " face starts at CONTROL_X"); eq(w.row.face.width, K.CONTROL_W, name .. " face is CONTROL_W wide")
        eq(w.label, w.row.label, name .. " label is the row's"); eq(w.label.text, name)
        eq(w.frame.width, 600, name .. " takes the row width")
        eq(w.LabelCut, nil, name .. " has no LabelCut")
        local controls = { Dropdown = { "button" }, Slider = { "slider", "valueText" }, Input = { "box" } }
        for _, key in ipairs(controls[name]) do
            Fire(w[key], "OnEnter")
            eq(w.row.wash.shown, true, name .. " " .. key .. " hover washes the row once")
            local washes = 0
            local function Count(f)
                for _, r in ipairs(rawget(f, "regions") or {}) do if r.color and r.color[4] == ns.UI.HOVER_ALPHA and r.shown then washes = washes + 1 end end
            end
            Count(w.row); Count(w.row.face); Count(w[key])
            eq(washes, 1, name .. " " .. key .. ": no other wash shows")
            Fire(w[key], "OnLeave")
            eq(w.row.wash.shown, false, name .. " " .. key .. " leaving clears the row wash")
        end
        w.opts.reason = "Requires: Questie"
        w:SetEnabled(false)
        for _, key in ipairs(controls[name]) do
            eq(w[key].mouse, false, name .. " " .. key .. " lets the row take the hover while disabled")
        end
        local lines
        local show = ns.UI.ShowLinesTooltip
        ns.UI.ShowLinesTooltip = function(_, l) lines = l end
        Fire(w.row, "OnEnter")
        eq(lines and lines[#lines].left, "Requires: Questie", name .. " disabled: the row tooltip names why")
        Fire(w.row, "OnLeave")
        ns.UI.ShowLinesTooltip = show
        w:SetEnabled(true)
        for _, key in ipairs(controls[name]) do eq(w[key].mouse, true, name .. " " .. key .. " takes the mouse again") end
    end

    for _, name in ipairs({ "Checkbox", "Action" }) do
        local w = W[name](Obj("Frame"), { label = string.rep("x", 60), run = NOOP, get = NOOP })
        w:Layout(150)
        eq(w.frame.width, 150, name .. " is exactly its cell wide"); eq(w.width, 150)
        eq(w:Height(), K.ROW_H, name .. " is 26 px tall")
        eq(w.LabelCut, nil, name .. " has no LabelCut")
        TooltipShows(w, string.rep("x", 60), name .. " tooltip shows the full cut label", w.hit or w.button)
    end

    for _, name in ipairs({ "Checkbox", "Action" }) do
        local w = W[name](Obj("Frame"), { label = "Go", desc = "Runs it", run = NOOP, get = NOOP, reason = "Requires: Questie" })
        local region = w.hit or w.button
        local lines
        local show = ns.UI.ShowLinesTooltip
        ns.UI.ShowLinesTooltip = function(_, l) lines = l end
        Fire(region, "OnEnter")
        eq(#lines, 2, name .. " enabled: no reason line")
        w:SetEnabled(false)
        Fire(region, "OnEnter")
        eq(lines[#lines].left, "Requires: Questie", name .. " disabled: the tooltip names why"); ok(lines[#lines].grey)
        eq(#lines, 3, name .. " disabled: the reason comes after the label and description")
        w:SetEnabled(true); w.opts.reason = nil; w:SetDim(true, "Switch on X first.")
        Fire(region, "OnEnter")
        eq(lines[#lines].left, "Switch on X first.", name .. " dimmed: the tooltip names the switch")
        w:SetDim(false)
        Fire(region, "OnEnter")
        eq(#lines, 2, name .. " lit again: no reason line")
        ns.UI.ShowLinesTooltip = show
    end

    for _, how in ipairs({ "dimmed", "disabled" }) do
        local function Off(w)
            if how == "dimmed" then w:SetDim(true, "Switch on X first.") else w:SetEnabled(false) end
        end
        local s = Store(1)
        local cb = W.Checkbox(Obj("Frame"), { label = "C", get = s.get, set = s.set })
        Off(cb); Fire(cb.hit, "OnClick")
        eq(#s.sets, 0, how .. " checkbox does not toggle"); eq(cb.hit.enabled, false, how .. " checkbox hit is disabled")
        local ran = 0
        local act = W.Action(Obj("Frame"), { label = "A", run = function() ran = ran + 1 end })
        Off(act); Fire(act.button, "OnClick")
        eq(ran, 0, how .. " button does not run"); eq(act.button.enabled, false, how .. " button is disabled")
        local opened = #menus
        local dd = W.Dropdown(Obj("Frame"), { label = "D", get = s.get, set = s.set, values = { [1] = "One", [2] = "Two" } })
        dd:Refresh(); Off(dd); Fire(dd.button, "OnClick")
        eq(#menus, opened, how .. " dropdown does not open"); eq(dd.button.mouse, false, how .. " dropdown face leaves the mouse to the row")
        local sl = W.Slider(Obj("Frame"), { label = "S", get = s.get, set = s.set, range = { min = 0, max = 10, step = 1 } })
        sl:Refresh(); Off(sl)
        Fire(sl.slider, "OnValueChanged", 7, true)
        eq(#s.sets, 0, how .. " slider does not change"); eq(sl.slider.value, 1, how .. " slider snaps back to the stored value")
        sl.valueText:SetText("8"); Fire(sl.valueText, "OnEnterPressed")
        eq(#s.sets, 0, how .. " slider value box does not change it")
        local text = Store("Old")
        local inp = W.Input(Obj("Frame"), { label = "I", get = text.get, set = text.set })
        inp:Refresh(); Off(inp)
        inp.box:SetText("New"); Fire(inp.box, "OnEnterPressed"); Fire(inp.okButton, "OnClick")
        eq(#text.sets, 0, how .. " input does not change"); eq(inp.box.enabled, false, how .. " input box is disabled")
        local lines
        local show = ns.UI.ShowLinesTooltip
        ns.UI.ShowLinesTooltip = function(_, l) lines = l end
        if how == "dimmed" then
            for _, w in ipairs({ dd, sl, inp }) do
                Fire(w.row, "OnEnter")
                eq(lines and lines[#lines].left, "Switch on X first.", how .. " row keeps the reason in its tooltip")
                Fire(w.row, "OnLeave")
            end
        end
        ns.UI.ShowLinesTooltip = show
    end

    eq(K.CellWidth(600, 3), math.floor((600 - 10 - 2 * 10) / 3), "a 3-column cell")
    eq(K.CellWidth(600, 2), math.floor((600 - 10 - 10) / 2), "a 2-column cell")
    eq(K.CellWidth(601, 3), 190, "cells are whole pixels")
    ok(not pcall(K.CellWidth, 600, 4), "only 3 or 2 columns")

    for _, name in ipairs({ "Checkbox", "Dropdown", "Slider", "Action", "Input", "Header", "Paragraph" }) do
        local w = W[name](Obj("Frame"), { label = "L", get = function() end, values = {}, range = {} })
        ok(w.frame, name .. " has a frame")
        w:SetWidth(180)
        eq(w.frame.width, 180, name .. " takes its width")
        eq(type(w:Height()), "number", name .. " reports a height")
        ok(w:Height() > 0, name .. " height positive")
        w:Refresh()
        w:SetEnabled(false)
        w:SetEnabled(true)
    end

    do
        local s = Store(true)
        local cb = W.Checkbox(Obj("Frame"), { label = "A very long label that will not fit", desc = "What it does", get = s.get, set = s.set })
        cb:SetWidth(150)
        cb:Refresh()
        eq(cb.checked, true, "checkbox reads get on Refresh"); eq(cb.check.shown, true, "and shows its mark")
        s.value = false
        cb:Refresh()
        eq(cb.checked, false, "checkbox re-reads get"); eq(cb.check.shown, false, "an unchecked box shows no mark")
        Fire(cb.hit, "OnClick")
        eq(s.sets[1], true, "click sets the toggled value")
        eq(cb.checked, true, "click refreshes the box")
        eq(cb.label.wrap, false, "checkbox label does not wrap")
        eq(cb:Height(), 26, "a checkbox is one 26 px row"); eq(cb.frame.height, 26)
        eq(cb.box.width, 14, "the box is 14 px"); eq(cb.box.height, 14)
        eq(cb.box.points[1][1], "LEFT"); eq(cb.box.points[1][3], "LEFT", "the box is centred on the row")
        eq(cb.label.points[1][2], cb.box, "the label sits right of the box"); eq(cb.label.points[1][4], 6)
        eq(cb.label.width, 150 - 14 - 6, "a long label is cut to the cell")
        eq(cb.hit.width, 150, "the hit is the whole cell")
        local short = W.Checkbox(Obj("Frame"), { label = "On", get = s.get, set = s.set })
        short:SetWidth(150)
        eq(short.hit.width, 150, "a short label's hit is still the whole cell")
        eq(short.label.width, 10, "a short label keeps its own width")
        ok(cb.label.parent == cb.hit, "the label sits on the clickable part")
        eq(cb.label.color[1], 1, "the label is body white")
        Fire(cb.hit, "OnEnter"); eq(cb.wash.shown, true, "hover washes box and label")
        Fire(cb.hit, "OnLeave"); eq(cb.wash.shown, false)
        TooltipShows(cb, "What it does", "checkbox tooltip shows desc", cb.hit)
        TooltipShows(cb, "A very long label that will not fit", "checkbox tooltip shows the full label", cb.hit)
        cb:SetEnabled(false)
        eq(cb.hit:IsEnabled(), false, "disabled checkbox is not clickable")
        local sets = #s.sets
        Fire(cb.hit, "OnClick"); eq(#s.sets, sets, "and a click sets nothing")
        Fire(cb.hit, "OnEnter"); eq(cb.wash.shown, false, "nor does it wash")
        Fire(cb.hit, "OnLeave")
        TooltipShows(cb, "What it does", "disabled checkbox still shows its tooltip", cb.hit)
        cb:SetEnabled(true)
        eq(cb.hit:IsEnabled(), true)
    end

    do
        local s = Store("b")
        local values = { a = "Alpha", b = "Beta", c = "Gamma" }
        local dd = W.Dropdown(Obj("Frame"), { label = "Pick", desc = "Choose one", get = s.get, set = s.set,
            values = function() return values end, sorting = function() return { "c", "a", "b" } end })
        dd:Refresh()
        eq(dd.text.text, "Beta", "dropdown shows the current value's text"); eq(dd.label.text, "Pick", "its label is on the row")
        eq(dd.text.color[1], 1, "a white value"); eq(dd.text.wrap, false)
        eq(dd.text.points[1][1], "LEFT"); eq(dd.text.points[1][4], 6, "the value sits at inset 6")
        eq(dd:Height(), 26); eq(dd.button.kind, "Button", "the face is a raw button"); eq(rawget(dd.button, "template"), nil, "no template")
        eq(dd.button.parent, dd.row.face); eq(dd.button.width, K.CONTROL_W); eq(dd.button.height, K.FACE_H, "a 220 x 22 face")
        eq(dd.arrow.points[1][1], "RIGHT"); eq(dd.arrow.points[1][4], -6, "the arrow sits 6 px from the right")
        eq(dd.arrow.alpha, ns.UI.IDLE_ALPHA, "an idle arrow")
        Fire(dd.button, "OnEnter")
        eq(dd.arrow.alpha, 1, "hover lights the arrow"); eq(dd.row.wash.shown, true, "and washes the row")
        eq(rawget(dd, "wash"), nil, "the face has no wash of its own")
        local found
        for _, line in ipairs(tip.lines or {}) do if line == "Choose one" then found = true end end
        ok(found, "hovering the face shows the row's tooltip")
        Fire(dd.button, "OnLeave")
        eq(dd.arrow.alpha, ns.UI.IDLE_ALPHA); eq(dd.row.wash.shown, false)
        Fire(dd.button, "OnClick")
        local menu = menus[#menus]
        ok(menu, "dropdown opens UI.DropdownMenu")
        eq(menu.anchor, dd.button, "menu anchors to the face")
        eq(#menu.items, 3)
        eq(menu.items[1].text, "Gamma", "menu follows sorting")
        eq(menu.items[2].text, "Alpha"); eq(menu.items[3].text, "Beta")
        eq(menu.items[3].isActive, true, "current value is marked")
        ok(not menu.items[1].isActive, "others are not marked")
        menu.items[1].onClick()
        eq(s.sets[1], "c", "picking an item sets its key")
        eq(dd.text.text, "Gamma", "dropdown refreshes after set")
        TooltipShows(dd, "Choose one", "dropdown tooltip shows desc", dd.button)
        TooltipShows(dd, "Choose one", "and so does the row", dd.row)
        dd:SetEnabled(false)
        eq(dd.button:IsEnabled(), false, "disabled dropdown button")
        local opened = #menus
        Fire(dd.button, "OnClick"); eq(#menus, opened, "and opens no menu")
        Fire(dd.button, "OnEnter"); eq(dd.row.wash.shown, false, "nor hovers"); eq(dd.arrow.alpha, ns.UI.IDLE_ALPHA)
        Fire(dd.button, "OnLeave")
        local long = string.rep("v", 60)
        local wide = W.Dropdown(Obj("Frame"), { label = "P", get = function() return "a" end, values = { a = long } })
        wide:SetWidth(600); wide:Refresh()
        eq(wide.text.width, K.CONTROL_W - 6 - 12 - 6 - 6, "a long value is cut to 190 px inside the face")
        eq(wide.button.width, K.CONTROL_W, "and the face keeps its width")
        TooltipShows(wide, long, "the cut value is in the tooltip", wide.button)
        local blank = W.Dropdown(Obj("Frame"), { label = "Copy From", get = NOOP, values = { a = "A" } })
        blank:Refresh()
        eq(blank.text.text, "Choose...", "no value shows the placeholder"); eq(blank.text.color[1], 0.5, "in grey")
        local unknown = W.Dropdown(Obj("Frame"), { label = "P", get = function() return "zz" end, values = { a = "A" } })
        unknown:Refresh()
        eq(unknown.text.text, "Choose...", "a value that is no choice shows the placeholder, never the first choice")
        blank.opts = { label = "Mode", get = function() return "a" end, values = { a = "A" } }
        blank:Refresh()
        eq(blank.text.text, "A"); eq(blank.text.color[1], 1, "a pooled face turns white again with a value")
        eq(blank.label.text, "Mode", "and takes the new label")

        local plain = W.Dropdown(Obj("Frame"), { label = "P", get = function() return 2 end, set = NOOP,
            values = { [10] = "Ten", [2] = "Two", [1] = "One" } })
        Fire(plain.button, "OnClick")
        local items = menus[#menus].items
        eq(items[1].text, "One", "without sorting keys sort numerically")
        eq(items[2].text, "Two"); eq(items[3].text, "Ten")
        eq(items[2].isActive, true)

        local first = Store(1)
        local reused = W.Dropdown(Obj("Frame"), { label = "R", get = first.get, set = first.set, values = { [1] = "A", [2] = "B" } })
        Fire(reused.button, "OnClick")
        local open = menus[#menus].items
        local second = Store(1)
        reused.opts = { label = "R2", get = second.get, set = second.set, values = { [1] = "A", [2] = "B" } }
        open[2].onClick()
        eq(first.sets[1], 2, "a menu commits to the options it opened with")
        eq(#second.sets, 0, "not to the options of a reused widget")

        local count = #menus
        local empty = W.Dropdown(Obj("Frame"), { label = "E", get = NOOP, set = NOOP, values = {} })
        Fire(empty.button, "OnClick")
        eq(#menus, count, "a dropdown without values opens no menu")
    end

    do
        local store = { v = 0.5 }
        local root = { type = "group", args = { scale = { type = "range", name = "Scale", desc = "How big",
            min = 0, max = 1, step = 0.05, isPercent = true,
            get = function() return store.v end, set = function(_, v) store.v = v end } } }
        local control = ns.OptionsModel.Page(root, "").controls[1]
        local sl = W.Slider(Obj("Frame"), control)
        sl:Refresh()
        eq(sl.slider.min, 0, "slider min from range"); eq(sl.slider.max, 1, "slider max from range")
        eq(sl.slider.step, 0.05, "slider snaps to step"); eq(sl.slider.obey, true, "slider obeys the step on drag")
        eq(sl.slider.value, 0.5, "slider reads get on Refresh")
        eq(sl.valueText.text, "50%", "percent value text")
        eq(sl.label.text, "Scale")
        eq(sl.valueText.width, 48, "the value box is 48 px"); eq(sl.valueText.height, K.FACE_H)
        eq(sl.valueText.points[1][1], "RIGHT", "the value box sits at the face's right edge"); eq(sl.valueText.points[1][2], sl.row.face)
        eq(sl.label, sl.row.label, "the label is the row's")
        eq(sl.slider.points[1][1], "LEFT"); eq(sl.slider.points[1][2], sl.row.face, "the track starts at the face"); eq(sl.slider.points[1][4], 0)
        eq(sl.slider.width, 164, "a 164 px track"); eq(164 + 8 + 48, K.CONTROL_W, "track, gap and value box fill the face")
        TooltipShows(sl, "How big", "the track shows the row's tooltip", sl.slider)
        TooltipShows(sl, "How big", "and so does the value box", sl.valueText)
        eq(sl.track.height, 4, "a 4 px track"); eq(sl.thumb.width, 8); eq(sl.thumb.height, 14)
        eq(sl:Height(), 26, "a slider is one 26 px row")
        Fire(sl.slider, "OnValueChanged", 0.537, true)
        eq(store.v, 0.55, "user drag sets a snapped value")
        eq(sl.valueText.text, "55%", "value text follows the set")
        Fire(sl.slider, "OnValueChanged", 1.4, true)
        eq(store.v, 1, "set clamps to max")
        eq(sl.valueText.text, "100%")
        eq(sl.slider.value, 1, "slider refreshed to the clamped value")
        TooltipShows(sl, "How big", "slider tooltip shows desc")
        sl:SetEnabled(false)
        eq(sl.slider:IsEnabled(), false, "disabled slider")

        local n = Store(3)
        local plain = W.Slider(Obj("Frame"), { label = "N", get = n.get, set = n.set, range = { min = 0, max = 10, step = 0.5 } })
        plain:Refresh()
        eq(plain.valueText.text, "3", "integer value text")
        n.value = 1.25
        plain:Refresh()
        eq(plain.valueText.text, "1.25", "decimal value text")
        local sets = #n.sets
        plain:Refresh()
        eq(#n.sets, sets, "refresh does not call set")

        plain.opts = { label = "Pooled", get = n.get, set = n.set, range = { min = 0, max = 10 } }
        plain:Refresh()
        eq(plain.slider.step, 0, "a reused slider drops the old step")
        eq(plain.slider.obey, false, "and does not snap on drag")

        local writ = { v = 3 }
        local writRoot = { type = "group", args = { count = { type = "range", name = "Count", min = 2, max = 100, step = 1, bigStep = 5,
            get = function() return writ.v end, set = function(_, v) writ.v = v end } } }
        local wc = W.Slider(Obj("Frame"), ns.OptionsModel.Page(writRoot, "").controls[1])
        wc:Refresh()
        eq(wc.slider.step, 1, "dragging uses step, not bigStep")
        eq(wc.slider.obey, true)
        Fire(wc.slider, "OnValueChanged", 10, true)
        eq(writ.v, 10, "drag sets 10")
        ok(not rawget(wc.slider, "mouseWheel") and not wc.slider.scripts.OnMouseWheel, "the slider leaves the wheel to the page")
        writ.v = 3
        wc:Refresh()
        wc.valueText:SetFocus()
        wc.valueText:SetText("10")
        Fire(wc.valueText, "OnEnterPressed")
        eq(writ.v, 10, "typing 10 sets 10")
        eq(wc.valueText.text, "10", "the box shows the set value")
        eq(wc.valueText.focused, false, "enter clears focus")
        wc.valueText:SetFocus()
        wc.valueText:SetText("10.4")
        Fire(wc.valueText, "OnEnterPressed")
        eq(writ.v, 10, "a typed value snaps to the step")
        wc.valueText:SetFocus()
        wc.valueText:SetText("500")
        Fire(wc.valueText, "OnEnterPressed")
        eq(writ.v, 100, "a typed value clamps")
        wc.valueText:SetFocus()
        wc.valueText:SetText("abc")
        Fire(wc.valueText, "OnEnterPressed")
        eq(writ.v, 100, "text that is no number sets nothing")
        eq(wc.valueText.text, "100", "and reverts")
        wc.valueText:SetFocus()
        wc.valueText:SetText("7")
        Fire(wc.valueText, "OnEscapePressed")
        eq(writ.v, 100, "escape does not commit"); eq(wc.valueText.text, "100", "escape reverts")
        wc.valueText:SetFocus()
        wc.valueText:SetText("7")
        wc.valueText:ClearFocus()
        eq(writ.v, 100, "focus loss does not commit"); eq(wc.valueText.text, "100", "focus loss reverts")

        sl.opts.get = function() return store.v end
        sl:SetEnabled(true)
        sl.valueText:SetFocus()
        sl.valueText:SetText("25%")
        Fire(sl.valueText, "OnEnterPressed")
        eq(store.v, 0.25, "a typed percent sets the fraction")
    end

    do
        local runs = 0
        local b = W.Action(Obj("Frame"), { label = "Go", desc = "Runs it", run = function() runs = runs + 1 end })
        eq(b:Height(), 26, "an action is one 26 px row")
        eq(b.button.height, 22, "a 22 px stretch button"); eq(b.button.template, "UIMenuButtonStretchTemplate")
        eq(b.button.points[1][1], "LEFT", "left-aligned")
        b:Layout(150)
        eq(b.button.width, 150, "a short label still fills its cell"); eq(b.width, 150); eq(b.frame.width, 150)
        eq(b.label.width, 10, "a short label keeps its own width"); eq(b.label.points[1][1], "CENTER", "centred")
        local long = W.Action(Obj("Frame"), { label = "Show the test banner", run = NOOP })
        long.opts = { label = string.rep("x", 60), run = NOOP }
        long:SetWidth(188); long:Refresh()
        eq(long.width, 188, "a long label keeps the cell width"); eq(long.button.width, 188)
        eq(long.label.width, 188 - 24, "and is cut inside the button")
        long:SetWidth(392); long:Refresh()
        eq(long.width, 392, "a wider cell gives a wider button, never its text width")
        Fire(b.button, "OnClick")
        eq(runs, 1, "button runs without confirm")
        TooltipShows(b, "Runs it", "button tooltip shows desc", b.button)
        b:SetEnabled(false)
        eq(b.button:IsEnabled(), false, "disabled button")

        local before = #popups
        local c = W.Action(Obj("Frame"), { label = "Reset", run = function() runs = runs + 1 end,
            confirmText = function() return "Really reset?" end })
        Fire(c.button, "OnClick")
        eq(runs, 1, "confirm button waits")
        eq(#popups, before + 1, "confirm popup shown")
        local p = popups[#popups]
        eq(p.which, "KLH_OPTIONS_CONFIRM"); eq(p.text, "Really reset?")
        local dialog = _G.StaticPopupDialogs.KLH_OPTIONS_CONFIRM
        ok(dialog, "confirm popup registered")
        dialog.OnAccept(nil, p.data)
        eq(runs, 2, "accepting runs")
        Fire(c.button, "OnClick")
        dialog.OnCancel(nil, popups[#popups].data)
        eq(runs, 2, "cancelling does not run")

        local str = W.Action(Obj("Frame"), { label = "X", run = function() runs = runs + 1 end, confirm = "Sure?" })
        Fire(str.button, "OnClick")
        eq(popups[#popups].text, "Sure?", "string confirm is the text")
        local yes = W.Action(Obj("Frame"), { label = "Wipe", run = NOOP, confirm = true })
        Fire(yes.button, "OnClick")
        eq(popups[#popups].text, "Wipe", "confirm true asks with the label")
        eq(runs, 2)
    end

    do
        local s = Store(false)
        local before = #popups
        local cb = W.Checkbox(Obj("Frame"), { label = "Danger", get = s.get, set = s.set,
            confirmText = function(pending) return pending and "Turn on?" or nil end })
        cb:Refresh()
        Fire(cb.hit, "OnClick")
        eq(#s.sets, 0, "set with confirm waits")
        eq(#popups, before + 1)
        eq(popups[#popups].text, "Turn on?", "confirm text gets the pending value")
        _G.StaticPopupDialogs.KLH_OPTIONS_CONFIRM.OnCancel(nil, popups[#popups].data)
        eq(#s.sets, 0); eq(cb.checked, false, "cancel keeps the old value")
        Fire(cb.hit, "OnClick")
        _G.StaticPopupDialogs.KLH_OPTIONS_CONFIRM.OnAccept(nil, popups[#popups].data)
        eq(s.sets[1], true, "accept sets"); eq(cb.checked, true)
    end

    do
        local s = Store("Old")
        local inp = W.Input(Obj("Frame"), { label = "Name", desc = "Profile name", get = s.get, set = s.set })
        local initialInsets = inp.box.insetCalls
        inp:Refresh()
        eq(inp.box.insetCalls, initialInsets, "refresh does not reapply unchanged input insets")
        eq(inp.box.text, "Old", "input reads get on Refresh")
        inp.box:SetText("Typing")
        Fire(inp.box, "OnTextChanged")
        eq(inp.box.insetCalls, initialInsets + 1, "dirty input updates insets once")
        Fire(inp.box, "OnTextChanged")
        inp:Paint()
        eq(inp.box.insetCalls, initialInsets + 1, "unchanged dirty input does not repeat inset writes")
        inp:Refresh()
        eq(inp.box.insetCalls, initialInsets + 2, "clean input restores insets")
        inp.box:SetFocus()
        inp.box:SetText("New")
        Fire(inp.box, "OnEnterPressed")
        eq(s.sets[1], "New", "enter commits")
        eq(#s.sets, 1, "focus loss after enter does not commit again")
        eq(inp.box.focused, false, "enter clears focus")
        inp.box:SetFocus()
        inp.box:SetText("Typed")
        inp.box:ClearFocus()
        eq(#s.sets, 1, "focus loss does not commit")
        inp:Refresh()
        eq(inp.box.text, "Typed", "focus loss keeps the typed text pending through a refresh")
        eq(inp.okButton.shown, true, "with OK still offered")
        Fire(inp.box, "OnEscapePressed")
        eq(inp.box.text, "New", "escape drops the pending text")
        inp.frame:Hide()
        inp.box:SetFocus()
        inp.box:SetText("Closed")
        inp.box:ClearFocus()
        eq(#s.sets, 1, "focus lost by hiding the page does not commit")
        eq(inp.box.text, "New", "and reverts the typed text")
        inp.frame:Show()
        inp.box:SetFocus()
        inp.box:SetText("Discard")
        Fire(inp.box, "OnEscapePressed")
        eq(#s.sets, 1, "escape does not commit")
        eq(inp.box.text, "New", "escape reverts")
        eq(inp.okButton.shown, false, "no OK button while the text is saved")
        inp.box:SetFocus()
        inp.box:SetText("Clicked")
        Fire(inp.box, "OnTextChanged")
        eq(inp.okButton.shown, true, "OK button shows while the text differs")
        Fire(inp.okButton, "OnClick")
        eq(s.sets[2], "Clicked", "OK commits the text")
        eq(inp.okButton.shown, false, "OK hides after the commit")
        eq(inp.box.focused, false, "OK clears focus")

        local falsy = W.Input(Obj("Frame"), { label = "New", get = function() return false end, set = NOOP })
        falsy:Refresh()
        eq(falsy.box.text, "", "get returning false shows an empty box")

        local blank = Store(nil)
        local new = W.Input(Obj("Frame"), { label = "New", get = blank.get, set = function(v) blank.sets[#blank.sets + 1] = v end })
        new:Refresh()
        eq(new.box.text, "", "nil value shows empty")
        new.box:SetFocus(); new.box:SetText("Fresh")
        Fire(new.box, "OnEnterPressed")
        eq(#blank.sets, 1, "a set that leaves get unchanged commits once")
        TooltipShows(inp, "Profile name", "input tooltip shows desc")
        inp:SetEnabled(false)
        eq(inp.box:IsEnabled(), false, "disabled input")
        eq(inp:Height(), 26, "an input is one 26 px row"); eq(inp.label, inp.row.label, "its label is on the row")
        eq(inp.box.parent, inp.row.face); eq(inp.box.points[1][2], inp.row.face); eq(inp.box.points[1][4], 0)
        eq(inp.box.width, K.CONTROL_W); eq(inp.box.height, K.FACE_H, "a 220 x 22 box")
        eq(inp.okButton.parent, inp.box, "OK sits inside the box"); eq(inp.okButton.points[1][1], "RIGHT")
        TooltipShows(inp, "Profile name", "the box shows the row's tooltip", inp.box)
        eq(inp.okButton.template, "UIMenuButtonStretchTemplate")
    end

    do
        local L = ns.UI.Layout
        eq(K.ROW_H, L.HEADER_H, "a settings row is a header tall"); eq(K.FACE_H, 22)
        eq(K.CONTROL_X, 280); eq(K.CONTROL_W, 220)
        eq(K.LABEL_W, K.CONTROL_X - L.LABEL_X - L.GROUP_GAP, "the label ends a group gap before the control")
        local lines
        local show = ns.UI.ShowLinesTooltip
        ns.UI.ShowLinesTooltip = function(_, l) lines = l end
        local reason = "Requires: Questie"
        local row = K.Row(Obj("Frame"), { reason = function() return reason end })
        row.label:SetText("Show waypoints with")
        row:SetTip(function() return { { left = "Show waypoints with", gold = true }, { left = "Picks the tool." } } end)
        eq(row.height, 26, "the row is 26 px"); eq(row.label:GetWidth(), K.LABEL_W, "the label is LABEL_W wide")
        eq(row.label.wrap, false, "the label never wraps"); eq(row.label.color[1], 1, "a white label")
        eq(row.label.points[1][1], "LEFT"); eq(row.label.points[1][4], L.LABEL_X, "the label starts at LABEL_X")
        eq(row.face.points[1][1], "TOPLEFT"); eq(row.face.points[1][4], K.CONTROL_X, "the face starts at CONTROL_X")
        eq(row.face.points[1][5], -(26 - K.FACE_H) / 2, "and is centred in the row")
        eq(row.face.width, K.CONTROL_W); eq(row.face.height, K.FACE_H)
        Fire(row, "OnEnter")
        eq(row.wash.shown, true, "hover washes the row"); eq(#lines, 2, "the given lines, no reason while enabled")
        Fire(row, "OnLeave")
        eq(row.wash.shown, false, "leaving clears the wash")

        row:SetEnabled(false)
        eq(row.label.color[1], 0.5, "disabled: the label is grey"); eq(row.face.alpha, ns.UI.DISABLED_ALPHA, "and the face dims")
        Fire(row, "OnEnter")
        eq(row.wash.shown, false, "no hover while disabled")
        eq(lines[#lines].left, reason); ok(lines[#lines].grey, "the tooltip names why, in grey")
        Fire(row, "OnLeave")
        row:SetEnabled(true)
        eq(row.label.color[1], 1, "enabled again: white"); eq(row.face.alpha, 1)

        local long = string.rep("x", 80)
        row.label:SetText(long)
        row:SetTip(function() return { { left = "Short", gold = true } } end)
        ok(row:LabelCut(), "a 400 px label is cut")
        Fire(row, "OnEnter")
        eq(lines[1].left, long, "the full label comes first"); ok(lines[1].gold); eq(lines[2].left, "Short")
        Fire(row, "OnLeave")
        row:SetTip(function() return { { left = long, gold = true } } end)
        Fire(row, "OnEnter")
        eq(#lines, 1, "a label already first is not repeated")
        Fire(row, "OnLeave")
        local shared = { { left = "Show waypoints with", gold = true } }
        row.label:SetText("Show waypoints with")
        row:SetTip(function() return shared end)
        row:SetEnabled(false)
        Fire(row, "OnEnter"); Fire(row, "OnLeave"); Fire(row, "OnEnter")
        eq(#lines, 2, "hovering twice adds the reason once"); eq(lines[2].left, reason)
        eq(#shared, 1, "the tip's own table is left alone")
        Fire(row, "OnLeave")
        row.label:SetText(long)
        Fire(row, "OnEnter")
        eq(#shared, 1, "nor does a cut label write into it")
        Fire(row, "OnLeave")
        row:SetEnabled(true)
        ns.UI.ShowLinesTooltip = show

        local create = _G.CreateFrame
        local base = { SetEnabled = NOOP, EnableMouse = NOOP }
        for k, fn in pairs(Methods) do base[k] = base[k] or fn end
        local first = true
        _G.CreateFrame = function(kind, name, parent, template)
            local o = create(kind, name, parent, template)
            if first then first = false; setmetatable(o, { __index = base }) end
            return o
        end
        local clashed, why = pcall(K.Row, Obj("Frame"), {})
        _G.CreateFrame = create
        ok(not clashed and tostring(why):find("SetEnabled", 1, true), "a row method that would shadow a frame method errors: " .. tostring(why))

        local ww = K.New({}, row, K.ROW_H)
        ww.row, ww.label = row, row.label
        ww:SetEnabled(false)
        eq(row.label.color[1], 0.5, "Widget:Paint greys a row widget's label"); eq(row.face.alpha, ns.UI.DISABLED_ALPHA)
        eq(row.alpha, 1, "the row itself stays opaque so the label reads grey, not faded")
        ww:SetEnabled(true); ww:SetDim(true)
        eq(row.label.color[1], 0.5, "a dimmed block greys it too")
        ww:SetDim(false); eq(row.label.color[1], 1)
    end

    do
        local h = W.Header(Obj("Frame"), { label = "Section" })
        h:SetWidth(600)
        h:Refresh()
        eq(h.label.text, "Section", "header label")
        eq(h:Height(), 26); eq(h.label.points[1][1], "LEFT"); eq(h.label.points[1][4], ns.UI.Layout.LABEL_X)
        eq(h.rule.height, 1, "a 1 px rule")
        eq(h.rule.points[1][1], "BOTTOMLEFT"); eq(h.rule.points[2][1], "BOTTOMRIGHT", "on the last pixel row, full width")
        eq(h.note.shown, false, "no note")
        eq(h.label.color[2], 0.82, "gold")

        local gated = W.Header(Obj("Frame"), { label = "Quest Sync", note = "Requires: Questie" })
        gated:SetWidth(600); gated:Refresh()
        eq(gated.note.text, "Requires: Questie"); eq(gated.note.shown, true, "a gated feature names what it needs")
        eq(gated.note.points[1][2], gated.label, "right of the title")
        eq(gated.label.color[1], 0.5, "and its title is grey")

        local made, create = {}, _G.CreateFrame
        _G.CreateFrame = function(kind, ...)
            made[#made + 1] = kind
            return create(kind, ...)
        end
        local sw = W.Header(Obj("Frame"), { label = "Layer Prompt", toggle = { label = "Enable", get = function() return true end, set = NOOP } })
        _G.CreateFrame = create
        sw:SetWidth(600); sw:Refresh()
        eq(sw.switch, nil, "W.Header has no switch")
        eq(table.concat(made, ","), "Frame", "W.Header has no switch child")
        eq(sw.label.color[2], 0.82, "a header stays gold whatever the old toggle field says")
    end

    do
        local t = W.Paragraph(Obj("Frame"), { label = string.rep("word ", 40), fontSize = "large" })
        t:SetWidth(100)
        t:Refresh()
        eq(t.text.wrap, true, "text wraps")
        eq(t.text.width, 100, "text spans the width")
        local tall = t:Height()
        t:SetWidth(600)
        ok(t:Height() < tall, "text height follows the wrapped height")
        local small = W.Paragraph(Obj("Frame"), { label = "x" })
        ok(t.text.font ~= small.text.font, "fontSize picks a different role")
        eq(t.text.color[1], 0.5, "help text is grey"); eq(small.text.color[1], 0.5, "and so are the small lines")
        eq(small:Height(), 12 + 4, "a text row is its string height plus 4")
        eq(W.Paragraph(Obj("Frame"), { label = "" }):Height(), 0, "an empty line takes no height")
        local lead = W.Paragraph(Obj("Frame"), { label = "\n\nProfiles text" })
        eq(lead.text.text, "Profiles text", "a leading newline is trimmed")
        eq(W.Paragraph(Obj("Frame"), { label = "\n" }):Height(), 0, "a blank line takes no height")
    end

    do
        local plainCreate = _G.CreateFrame
        local unset = { color = true, idleColor = true, idleAlpha = true, pressed = true, dot = true }
        _G.CreateFrame = function(...)
            local o = plainCreate(...)
            local mt = getmetatable(o)
            local index = mt.__index
            mt.__index = function(t, k)
                if unset[k] then return nil end
                return index(t, k)
            end
            return o
        end
        local backing, added, removed = { "Alt", "Bank" }, {}, {}
        local removeResult = true
        local function Make(items)
            backing = items
            removeResult = true
            added, removed = {}, {}
            return W.List(Obj("Frame"), { label = "Senders", desc = "Kept mail",
                items = function() return backing end,
                add = function(text) added[#added + 1] = text; backing[#backing + 1] = text; return true end,
                remove = function(entry)
                    removed[#removed + 1] = entry
                    if not removeResult then return false end
                    for i, v in ipairs(backing) do if v == entry then table.remove(backing, i); break end end
                    return true
                end })
        end
        local function Shown(list)
            local n = 0
            for _, r in ipairs(list.rows) do if r.shown ~= false then n = n + 1 end end
            return n
        end

        local list = Make({ "Alt", "Bank" })
        list:SetWidth(600); list:Refresh()
        eq(Shown(list), 2, "a list shows one row per entry")
        eq(list.rows[1].text.text, "Alt"); eq(list.rows[2].text.text, "Bank")
        eq(list.label.text, "Senders", "the first line is the row label")
        eq(list.row.face.points[1][4], K.CONTROL_X, "the box sits in the face")
        eq(list.box.width, K.CONTROL_W)

        list.box:SetText("  Mats ")
        Fire(list.addButton, "OnClick")
        eq(added[1], "Mats", "Add hands the trimmed text to add")
        eq(Shown(list), 3, "the new entry is listed"); eq(list.box:GetText(), "", "the box clears")

        list.box:SetText("Guild"); Fire(list.box, "OnEnterPressed")
        eq(added[2], "Guild", "Enter adds too"); eq(Shown(list), 4)

        local before = #added
        list.box:SetText("   "); Fire(list.addButton, "OnClick"); Fire(list.box, "OnEnterPressed")
        list.box:SetText(""); Fire(list.addButton, "OnClick")
        eq(#added, before, "an empty or blank box never calls add")

        local refusing = W.List(Obj("Frame"), { label = "R", items = function() return {} end, add = function() return false end })
        local highlights = {}
        local function Count(self) highlights[self] = (highlights[self] or 0) + 1 end
        refusing.box.HighlightText, list.box.HighlightText = Count, Count
        refusing.box:SetText("dup"); Fire(refusing.addButton, "OnClick")
        eq(refusing.box:GetText(), "dup", "a refused add keeps the text")
        eq(highlights[refusing.box], 1, "a refused add highlights the text")
        list.box:SetText("Fresh"); Fire(list.addButton, "OnClick")
        eq(highlights[list.box], nil, "an accepted add highlights nothing")
        table.remove(backing); table.remove(added); list:Refresh()

        Fire(list.rows[1].remove, "OnClick")
        eq(removed[1], "Alt", "remove names the entry"); eq(Shown(list), 3, "and the entry goes")
        eq(list.rows[1].text.text, "Bank")

        for _, n in ipairs({ 0, 1, 12 }) do
            local items = {}
            for i = 1, n do items[i] = "E" .. i end
            local l = Make(items)
            l:SetWidth(600); l:Refresh()
            eq(l:Height(), K.ROW_H * (1 + n), n .. " entries: one row step each"); eq(l.frame.height, l:Height())
            eq(Shown(l), n)
        end

        for _, how in ipairs({ "disabled", "dimmed" }) do
            local l = Make({ "Alt" })
            l:Refresh()
            if how == "disabled" then l:SetEnabled(false) else l:SetDim(true, "Switch on X first.") end
            l.box:SetText("New"); Fire(l.box, "OnEnterPressed"); Fire(l.addButton, "OnClick")
            Fire(l.rows[1].remove, "OnClick")
            eq(#added + #removed, 0, how .. " list does not act")
            eq(l.box.enabled, false, how .. " box is off"); eq(l.box.mouse, false)
        end

        local typed = Make({ "Alt", "Bank" })
        typed:SetWidth(600); typed:Refresh()
        typed.box:SetFocus(); typed.box:SetText("half")
        Fire(typed.rows[1].remove, "OnClick")
        eq(typed.box:GetText(), "half", "removing keeps text typed in the focused box")
        eq(Shown(typed), 1)
        typed.box:ClearFocus(); typed.box:SetText("")
        typed:Refresh()
        eq(typed.box:GetText(), "half", "text left pending on blur survives a rebuild")

        Fire(typed.box, "OnEscapePressed")
        eq(typed.box:GetText(), "", "Escape clears the box"); eq(typed.box.focused, false)
        typed:Refresh()
        eq(typed.box:GetText(), "", "and nothing stays pending")

        local stuck = Make({ "Alt", "Bank" })
        stuck:SetWidth(600); stuck:Refresh()
        removeResult = false
        local refreshes, refresh = 0, stuck.Refresh
        stuck.Refresh = function(self) refreshes = refreshes + 1; return refresh(self) end
        Fire(stuck.rows[1].remove, "OnClick")
        eq(refreshes, 0, "a refused remove does not redraw")
        eq(Shown(stuck), 2, "a refused remove leaves the rows alone"); eq(stuck.rows[1].text.text, "Alt")

        local moved = Make({ "Alt" })
        moved.opts.id = "profileA"
        moved:SetWidth(600); moved:Refresh()
        moved.box:SetFocus(); moved.box:SetText("typed")
        moved.opts.id = "profileB"
        moved:Refresh()
        eq(moved.box:GetText(), "", "a focused box under a new key does not carry the old text over")

        local modeItems = {
            { text = "Raid", mode = "contains" }, { text = "Mats", mode = "exact" },
        }
        local mAdded, mRemoved, mSet, setResult = {}, {}, {}, true
        local ml = W.List(Obj("Frame"), { label = "Subjects", items = function() return modeItems end,
            modes = { { value = "contains", text = "Contains" }, { value = "exact", text = "Exact" } },
            add = function(text, mode) mAdded[#mAdded + 1] = { text, mode }; return true end,
            remove = function(text, mode) mRemoved[#mRemoved + 1] = { text, mode }; return true end,
            setMode = function(text, to, from)
                mSet[#mSet + 1] = { text, to, from }
                if not setResult then return false end
                for _, e in ipairs(modeItems) do if e.text == text then e.mode = to end end
                return true
            end })
        ml:SetWidth(600); ml:Refresh()
        eq(ml.modeButton.text:GetText(), "Contains", "the picker shows the default mode")
        ok(ml.modeButton.arrow ~= nil, "the picker is a dropdown field with an arrow")
        eq(ml.box.width, K.CONTROL_W - K.BUTTON_W - K.GAP, "the box narrows for the picker")
        eq(ml.modeButton.width, K.BUTTON_W, "the picker is as wide as Add"); eq(ml.addButton.width, K.BUTTON_W)
        ml.box:SetText("One"); Fire(ml.addButton, "OnClick")
        eq(mAdded[1][2], "contains", "Add passes the default mode")
        Fire(ml.modeButton, "OnClick")
        local picker = menus[#menus]
        eq(picker.anchor, ml.modeButton); eq(#picker.items, 2); eq(picker.items[1].isActive, true)
        picker.items[2].onClick()
        eq(ml.modeButton.text:GetText(), "Exact", "choosing a mode shows it")
        ml.box:SetText("Two"); Fire(ml.addButton, "OnClick")
        eq(mAdded[2][1], "Two"); eq(mAdded[2][2], "exact", "Add passes the chosen mode")
        eq(ml.rows[1].text.text, "Raid"); eq(ml.rows[1].tag.text.text, "Contains")
        local tagAt, removeAt = ml.rows[1].tag.points[1], ml.rows[1].remove.points[1]
        eq(tagAt[1], "LEFT"); eq(tagAt[4], K.CONTROL_W - K.BUTTON_W, "the mode column starts where the picker does")
        eq(ml.rows[1].tag.width, K.BUTTON_W, "and is as wide as the picker"); eq(ml.rows[1].tag.text.points[1][1], "CENTER", "the mode is centred under it")
        eq(removeAt[1], "CENTER"); eq(removeAt[4], K.CONTROL_W + K.GAP + K.BUTTON_W / 2, "remove is centred under Add")
        eq(ml.rows[2].tag.text.text, "Exact", "each row shows its mode")
        Fire(ml.rows[1].tag, "OnMouseUp")
        eq(mSet[1][1], "Raid"); eq(mSet[1][2], "exact"); eq(mSet[1][3], "contains", "the label asks for the next mode")
        eq(ml.rows[1].tag.text.text, "Exact", "an accepted change redraws the row")
        Fire(ml.rows[2].tag, "OnMouseUp")
        eq(mSet[2][2], "contains", "the last mode wraps to the first")
        setResult = false
        local was = ml.rows[2].tag.text.text
        Fire(ml.rows[2].tag, "OnMouseUp")
        eq(ml.rows[2].tag.text.text, was, "a refused change leaves the row alone")
        Fire(ml.rows[2].remove, "OnClick")
        eq(mRemoved[1][1], "Mats"); eq(mRemoved[1][2], "contains", "remove passes the mode")

        local fixed = W.List(Obj("Frame"), { label = "F", items = function() return modeItems end,
            modes = { { value = "contains", text = "Contains" }, { value = "exact", text = "Exact" } },
            add = function() return true end })
        fixed:SetWidth(600); fixed:Refresh()
        eq(fixed.rows[1].tag.mouse, false, "without setMode the label is not clickable")
        Fire(fixed.rows[1].tag, "OnMouseUp")
        eq(#mSet, 3, "and does nothing")

        ok(rawget(list, "modeButton") == nil, "a list without modes has no picker"); ok(rawget(list.rows[1], "tag") == nil)

        _G.CreateFrame = plainCreate
    end
end)

for _, k in ipairs(NAMES) do _G[k] = saved[k] end
if not ran then error(err, 0) end
