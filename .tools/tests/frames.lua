local F = {}

local STATE_KEY = "klh.frames"
local state = package.loaded[STATE_KEY] or {}
package.loaded[STATE_KEY] = state
function state.AfterFile()
    if state.restore then state.restore() end
end
F.STATE_KEY = STATE_KEY

local POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}
local PARENT_KIND = {
    Texture = "Region", FontString = "Region", Frame = "Region", Button = "Frame", CheckButton = "Button",
    EditBox = "Frame", ScrollFrame = "Frame", Slider = "Frame", StatusBar = "Frame", Cooldown = "Frame",
}

local function Inherit(base, own)
    return setmetatable(own or {}, { __index = base })
end

local function Mix(target, source)
    for k, v in pairs(source) do target[k] = v end
end

local function Color(r, g, b, a)
    return { r, g, b, a or 1 }
end

local Region = {}
local Kinds = {}
local env

local function New(kind, name, parent, template)
    local methods = Kinds[kind]
    if not methods then error("frames.lua: unknown frame type " .. tostring(kind), 3) end
    local o = {
        kind = kind, name = name, parent = parent, template = template, scripts = {}, points = {}, children = {},
        shown = true, alpha = 1, enabled = true, events = {},
    }
    if parent then parent.children[#parent.children + 1] = o end
    return setmetatable(o, { __index = methods })
end

local function Visible(o)
    while o do
        if not o.shown then return false end
        o = o.parent
    end
    return true
end

local function Propagate(o, script)
    if o.scripts and o.scripts[script] then o.scripts[script](o) end
    for _, child in ipairs(o.children) do
        if child.shown then Propagate(child, script) end
    end
end

function Region:GetObjectType() return self.kind end
function Region:IsObjectType(kind)
    local k = self.kind
    while k do
        if k == kind then return true end
        k = PARENT_KIND[k]
    end
    return false
end
function Region:GetName() return self.name end
function Region:GetParent() return self.parent end
function Region:SetParent(parent)
    if self.parent then
        for i, child in ipairs(self.parent.children) do
            if child == self then table.remove(self.parent.children, i) break end
        end
    end
    self.parent = parent
    if parent then parent.children[#parent.children + 1] = self end
end
function Region:SetPoint(point, ...)
    if not POINTS[point] then error("frames.lua: unknown anchor point " .. tostring(point), 2) end
    local rel, relPoint = ...
    if type(rel) == "table" and type(relPoint) == "string" and not POINTS[relPoint] then
        error("frames.lua: unknown relative point " .. relPoint, 2)
    end
    local entry = { point, ... }
    for i, p in ipairs(self.points) do
        if p[1] == point then self.points[i] = entry return end
    end
    self.points[#self.points + 1] = entry
end
function Region:SetAllPoints(rel)
    rel = rel or self.parent
    self:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
    self:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function Region:ClearAllPoints() self.points = {} end
function Region:GetNumPoints() return #self.points end
function Region:GetPoint(i)
    local p = self.points[i or 1]
    if not p then return nil end
    local point, a, b, c, d = p[1], p[2], p[3], p[4], p[5]
    if type(a) == "number" then return point, self.parent, point, a, b or 0 end
    if a == nil then return point, self.parent, point, 0, 0 end
    if type(b) == "number" then return point, a, point, b, c or 0 end
    return point, a, b or point, c or 0, d or 0
end
function Region:SetWidth(w) self.width = w end
function Region:SetHeight(h) self.height = h end
function Region:SetSize(w, h) self.width, self.height = w, h end
function Region:GetWidth() return self.width or 0 end
function Region:GetHeight() return self.height or 0 end
function Region:GetTop() return self.top end
function Region:GetLeft() return self.left end
function Region:GetRight() return self.right end
function Region:GetBottom() return self.bottom end
function Region:GetSize() return self:GetWidth(), self:GetHeight() end
function Region:SetScale(s) self.scale = s end
function Region:GetScale() return self.scale or 1 end
function Region:Show()
    if self.shown then return end
    self.shown = true
    if Visible(self) then Propagate(self, "OnShow") end
end
function Region:Hide()
    if not self.shown then return end
    local was = Visible(self)
    if self.focused then self:ClearFocus() end
    self.shown = false
    if was then Propagate(self, "OnHide") end
end
function Region:SetShown(on) if on then self:Show() else self:Hide() end end
function Region:IsShown() return self.shown end
function Region:IsVisible() return Visible(self) end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetAlpha() return self.alpha end
function Region:IsMouseOver() return self.mouseOver == true end
function Region:SetDrawLayer(layer, sub) self.layer, self.subLayer = layer, sub end
function Region:GetDrawLayer() return self.layer, self.subLayer or 0 end

local Text = {}
function Text:SetText(s) self.text = s ~= nil and tostring(s) or "" end
function Text:GetText() return self.text end
function Text:SetTextColor(r, g, b, a) self.textColor = Color(r, g, b, a) end
function Text:SetFontObject(obj) self.fontObject, self.fontFromObject = obj, true end
function Text:GetFontObject() return self.fontObject end
function Text:SetFont(path, size, flags) self.font, self.fontFromObject = { path, size, flags }, false return true end
function Text:GetFont()
    local obj = self.fontObject
    if self.fontFromObject and type(obj) == "table" and obj.GetFont then return obj:GetFont() end
    if self.font then return self.font[1], self.font[2], self.font[3] end
end
function Text:SetJustifyH(j) self.justifyH = j end
function Text:SetJustifyV(j) self.justifyV = j end
function Text:SetSpacing(s) self.spacing = s end

local Enable = {}
function Enable:SetEnabled(on)
    on = on and true or false
    if on == self.enabled then return end
    self.enabled = on
    local fn = self.scripts[on and "OnEnable" or "OnDisable"]
    if fn then fn(self) end
end
function Enable:IsEnabled() return self.enabled end
function Enable:Enable() self:SetEnabled(true) end
function Enable:Disable() self:SetEnabled(false) end

local Texture = Inherit(Region)
function Texture:SetTexture(file) self.file, self.atlas, self.colorTexture = file, nil, nil end
function Texture:SetAtlas(atlas) self.atlas, self.file, self.colorTexture = atlas, nil, nil end
function Texture:GetTexture() return self.file end
function Texture:GetAtlas() return self.atlas end
function Texture:SetDesaturated(on) self.desaturated = on and true or false end
function Texture:SetVertexColor(r, g, b, a) self.vertexColor, self.alpha = Color(r, g, b, a), a or 1 end
function Texture:SetColorTexture(r, g, b, a) self.colorTexture, self.file, self.atlas = Color(r, g, b, a), nil, nil end
function Texture:SetTexCoord(...) self.texCoord = { ... } end
function Texture:SetBlendMode(mode) self.blendMode = mode end
function Texture:SetRotation(rad) self.rotation = rad end
function Texture:SetHorizTile(on) self.horizTile = on and true or false end
function Texture:AddMaskTexture(mask) self.masks = self.masks or {}; self.masks[#self.masks + 1] = mask end

local FontString = Inherit(Region)
Mix(FontString, Text)
function FontString:SetWordWrap(on) self.wordWrap = on and true or false end
function FontString:SetMaxLines(n) self.maxLines = n end
local function Measure(fs)
    local text = fs.text or ""
    if not (env and env.realWidths) then return #text * 5 end
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local size = select(2, fs:GetFont()) or 12
    return #plain * 0.55 * size
end
function FontString:GetStringWidth() return Measure(self) end
function FontString:GetUnboundedStringWidth() return Measure(self) end
function FontString:GetStringHeight()
    if (self.text or "") == "" then return 0 end
    local w = self.width
    if self.wordWrap == false or not w or w <= 0 then return 12 end
    local lines = math.max(1, math.ceil(self:GetStringWidth() / w))
    if self.maxLines and self.maxLines > 0 then lines = math.min(lines, self.maxLines) end
    local h = self.height
    if h and h > 0 then lines = math.min(lines, math.max(1, math.floor(h / 12))) end
    return 12 * lines
end

local Frame = Inherit(Region)
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = old and function(...) old(...); fn(...) end or fn
end
function Frame:CreateTexture(name, layer)
    local t = New("Texture", name, self)
    t.layer = layer
    return t
end
function Frame:CreateFontString(name, layer)
    local t = New("FontString", name, self)
    t.layer, t.text = layer, ""
    return t
end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:IsEventRegistered(event) return self.events[event] == true end
function Frame:EnableMouse(on) self.mouse = on and true or false end
function Frame:EnableMouseWheel(on) self.mouseWheel = on and true or false end
function Frame:EnableKeyboard(on)
    if env.combat then error("frames.lua: EnableKeyboard in combat", 2) end
    self.keyboard = on and true or false
end
function Frame:SetPropagateKeyboardInput(on)
    if env.combat then error("frames.lua: SetPropagateKeyboardInput in combat", 2) end
    self.propagate = on and true or false
end
function Frame:SetMovable(on) self.movable = on and true or false end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving, self.sizing = false, nil end
function Frame:StartSizing(point) self.sizing = point end
function Frame:SetResizable(on) self.resizable = on end
function Frame:SetResizeBounds(...) self.resizeBounds = { ... } end
function Frame:RegisterForDrag(...) self.drag = { ... } end
function Frame:SetClampedToScreen(on) self.clamped = on and true or false end
function Frame:SetDontSavePosition(on) self.dontSavePosition = on and true or false end
function Frame:Raise() self.raised = true end
function Frame:SetToplevel(on) self.toplevel = on and true or false end
function Frame:SetFrameStrata(s) self.strata = s end
function Frame:GetFrameStrata()
    if self.strata then return self.strata end
    return self.parent and self.parent.GetFrameStrata and self.parent:GetFrameStrata() or "MEDIUM"
end
function Frame:SetFrameLevel(level) self.level = level end
function Frame:GetFrameLevel()
    if self.level then return self.level end
    return self.parent and self.parent.GetFrameLevel and self.parent:GetFrameLevel() + 1 or 0
end
function Frame:SetClipsChildren(on) self.clips = on and true or false end
function Frame:DesaturateHierarchy(v) self.desaturation = v end
function Frame:CreateMaskTexture(name, layer)
    local t = New("Texture", name, self)
    t.layer, t.mask = layer, true
    return t
end
function Frame:SetHitRectInsets(...) self.hitInsets = { ... } end
function Frame:GetChildren()
    local out = {}
    for _, c in ipairs(self.children) do
        if Kinds[c.kind] ~= Texture and Kinds[c.kind] ~= FontString then out[#out + 1] = c end
    end
    return unpack(out)
end
function Frame:GetRegions()
    local out = {}
    for _, c in ipairs(self.children) do
        if Kinds[c.kind] == Texture or Kinds[c.kind] == FontString then out[#out + 1] = c end
    end
    return unpack(out)
end

local Button = Inherit(Frame)
Mix(Button, Enable)
function Button:SetText(s)
    self.text = s ~= nil and tostring(s) or ""
    if self.Text then self.Text:SetText(self.text) end
end
function Button:GetText() return self.text end
function Button:GetFontString() return self.Text end
function Button:GetTextWidth() return #(self.text or "") * 5 end
function Button:SetMotionScriptsWhileDisabled(on) self.motionWhileDisabled = on and true or false end
function Button:RegisterForClicks(...) self.clicks = { ... } end
function Button:SetAttribute(name, value) self.attributes = self.attributes or {}; self.attributes[name] = value end
function Button:GetAttribute(name) return self.attributes and self.attributes[name] end
function Button:SetNormalFontObject(obj) self.fontObject = obj end
function Button:SetHighlightFontObject(obj) self.highlightFontObject = obj end
function Button:SetDisabledFontObject(obj) self.disabledFontObject = obj end
function Button:LockHighlight() self.highlightLocked = true end
function Button:UnlockHighlight() self.highlightLocked = false end
function Button:SetNormalTexture(file) self.normalTexture = file end
function Button:SetPushedTexture(file) self.pushedTexture = file end
function Button:SetDisabledTexture(file) self.disabledTexture = file end
function Button:SetHighlightTexture(file, mode) self.highlightTexture, self.highlightMode = file, mode end
function Button:Click(button)
    if not self.enabled then return end
    if self.scripts.PreClick then self.scripts.PreClick(self, button or "LeftButton", false) end
    if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton", false) end
    if self.scripts.PostClick then self.scripts.PostClick(self, button or "LeftButton", false) end
end

local CheckButton = Inherit(Button)
function CheckButton:SetChecked(on) self.checked = on and true or false end
function CheckButton:GetChecked() return self.checked == true end

local EditBox = Inherit(Frame)
Mix(EditBox, Text)
Mix(EditBox, Enable)
function EditBox:SetAutoFocus(on) self.autoFocus = on and true or false end
function EditBox:SetMultiLine(on) self.multiLine = on and true or false end
function EditBox:IsMultiLine() return self.multiLine == true end
function EditBox:SetFocus() self.focused = true end
function EditBox:HasFocus() return self.focused == true end
function EditBox:ClearFocus()
    if not self.focused then return end
    self.focused = false
    if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
end
function EditBox:SetMaxLetters(n) self.maxLetters = n end
function EditBox:SetNumeric(on) self.numeric = on and true or false end
function EditBox:HighlightText() self.highlights = (self.highlights or 0) + 1 end
function EditBox:GetCursorPosition() return math.min(self.cursor or math.huge, #(self.text or "")) end
function EditBox:Insert(text)
    local all, at = self.text or "", self:GetCursorPosition()
    self.text, self.cursor = all:sub(1, at) .. text .. all:sub(at + 1), at + #text
end
function EditBox:SetCursorPosition(n) self.cursor = n end
function EditBox:SetTextInsets(...) self.insets = { ... } end

local ScrollFrame = Inherit(Frame)
function ScrollFrame:SetScrollChild(child) self.scrollChild = child end
function ScrollFrame:GetScrollChild() return self.scrollChild end
function ScrollFrame:SetVerticalScroll(v) self.verticalScroll = v end
function ScrollFrame:GetVerticalScroll() return self.verticalScroll or 0 end
function ScrollFrame:GetVerticalScrollRange()
    local child = self.scrollChild
    return math.max(0, (child and child:GetHeight() or 0) - self:GetHeight())
end

local Slider = Inherit(Frame)
Mix(Slider, Enable)
function Slider:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
function Slider:GetMinMaxValues() return self.min or 0, self.max or 0 end
function Slider:SetValue(v)
    if self.min then v = math.max(self.min, math.min(self.max, v)) end
    if v == self.value then return end
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v, false) end
end
function Slider:GetValue() return self.value or 0 end
function Slider:SetValueStep(s) self.step = s end
function Slider:SetObeyStepOnDrag(on) self.obeyStep = on and true or false end
function Slider:SetOrientation(o) self.orientation = o end
function Slider:SetThumbTexture(file) self.thumbTexture = file end

local StatusBar = Inherit(Frame)
StatusBar.SetMinMaxValues, StatusBar.GetMinMaxValues, StatusBar.GetValue = Slider.SetMinMaxValues, Slider.GetMinMaxValues, Slider.GetValue
function StatusBar:SetValue(v) self.value = v end
function StatusBar:SetStatusBarTexture(file) self.barTexture = file end
function StatusBar:SetStatusBarColor(r, g, b, a) self.barColor = Color(r, g, b, a) end

local Cooldown = Inherit(Frame)
function Cooldown:SetReverse(on) self.reverse = on and true or false end
function Cooldown:SetHideCountdownNumbers(on) self.hideNumbers = on and true or false end
function Cooldown:SetRotation(rad) self.rotation = rad end
function Cooldown:SetDrawEdge(on) self.drawEdge = on and true or false end
function Cooldown:SetDrawBling(on) self.drawBling = on and true or false end
function Cooldown:SetSwipeTexture(file) self.swipeTexture = file end
function Cooldown:SetSwipeColor(r, g, b, a) self.swipeColor = Color(r, g, b, a) end
function Cooldown:SetTexCoordRange(low, high) self.texCoordRange = { low, high } end
function Cooldown:Pause() self.paused = true end
function Cooldown:SetCooldown(start, duration) self.cooldown = { start, duration } end

local Backdrop = {}
function Backdrop:SetBackdrop(b) self.backdrop = b end
function Backdrop:SetBackdropColor(r, g, b, a) self.backdropColor = Color(r, g, b, a) end
function Backdrop:SetBackdropBorderColor(r, g, b, a) self.backdropBorderColor = Color(r, g, b, a) end

Kinds.Texture, Kinds.FontString, Kinds.Frame, Kinds.Button, Kinds.CheckButton = Texture, FontString, Frame, Button, CheckButton
Kinds.EditBox, Kinds.ScrollFrame, Kinds.Slider, Kinds.StatusBar, Kinds.Cooldown = EditBox, ScrollFrame, Slider, StatusBar, Cooldown

local function Tooltip()
    local t = env.tooltip
    local hooks = {}
    local tip = {}
    function tip.SetOwner(_, owner, anchor) t.owner, t.anchor, t.text, t.lines, t.itemID, t.currencyID = owner, anchor, nil, {}, nil, nil end
    function tip.GetOwner() return t.owner end
    function tip.IsOwned(_, owner) return t.owner == owner end
    function tip.SetText(_, text) t.text, t.lines = text, { { left = text } } end
    function tip.AddLine(_, text, r, g, b) t.lines[#t.lines + 1] = { left = text, r = r, g = g, b = b } end
    function tip.AddDoubleLine(_, left, right, lr, lg, lb, rr, rg, rb)
        t.lines[#t.lines + 1] = { left = left, right = right, r = lr, g = lg, b = lb, rightColor = { rr, rg, rb } }
    end
    function tip.SetItemByID(_, id) t.itemID = id end
    function tip.SetCurrencyByID(_, id) t.currencyID = id end
    function tip.Show() t.shown = true end
    function tip.Hide()
        local was = t.shown
        t.shown, t.owner = false, nil
        if was then for _, fn in ipairs(hooks.OnHide or {}) do fn(tip) end end
    end
    function tip.IsShown() return t.shown end
    function tip.GetHeight() return t.height or 12 * #t.lines end
    function tip.GetScale() return t.scale end
    function tip.SetScale(_, s) t.scale = s end
    function tip.HookScript(_, name, fn)
        hooks[name] = hooks[name] or {}
        table.insert(hooks[name], fn)
    end
    function tip.ClearAllPoints() t.points = {} end
    function tip.SetPoint(_, ...) t.points[#t.points + 1] = { ... } end
    return tip
end

local function AddTimer(delay, fn)
    env.seq = env.seq + 1
    local entry = setmetatable({ delay = delay or 0, due = env.clock + (delay or 0), seq = env.seq, fn = fn }, {
        __call = function(self) return self.fn() end,
    })
    env.timers[#env.timers + 1] = entry
    return entry
end

local function NextDue(limit)
    local best, at
    for i, t in ipairs(env.timers) do
        if (not limit or t.due <= limit) and (not best or t.due < best.due or (t.due == best.due and t.seq < best.seq)) then
            best, at = t, i
        end
    end
    if best then table.remove(env.timers, at) end
    return best
end

local SCROLL_ROWS = 4
local SCROLL_STEP = 40

local function Fire(self, event, ...)
    for _, cb in ipairs(self.callbacks and self.callbacks[event] or {}) do cb.fn(cb.owner, ...) end
end

local function DataProvider(list)
    local dp = { collection = list or {} }
    function dp.GetSize(self) return #self.collection end
    function dp.IsEmpty(self) return #self.collection == 0 end
    function dp.GetCollection(self) return self.collection end
    function dp.Find(self, i) return self.collection[i] end
    function dp.Enumerate(self, from, to)
        local i, last = (from or 1) - 1, to or #self.collection
        return function()
            i = i + 1
            if i <= last then return i, self.collection[i] end
        end
    end
    return dp
end

local function GridView(stride, top, bottom, left, right, hSpace, vSpace)
    local v = { stride = stride, padding = { top, bottom, left, right }, hSpacing = hSpace, vSpacing = vSpace }
    function v.SetElementInitializer(self, template, fn) self.template, self.initializer = template, fn end
    function v.SetElementExtent()
        error("SetElementExtent is unsupported in ScrollBoxListBiaxalViewMixin. Use SetElementSize(width, height) or SetElementSizeCalculator().")
    end
    function v.SetElementSize(self, w, h) self.elementSize = { math.max(w, 1), math.max(h, 1) } end
    function v.GetStride(self) return self.stride end
    function v.SetStride(self, s) self.stride = s end
    return v
end

local function LinearView(top, bottom, left, right, spacing)
    local v = { linear = true, pools = {} }
    function v.SetPadding(self, t, b, l, r, s) self.padding = { t or 0, b or 0, l or 0, r or 0 }; self.spacing = s or 0 end
    function v.SetElementFactory(self, fn) self.elementFactory = fn end
    function v.SetElementInitializer(self, frameType, fn)
        self:SetElementFactory(function(factory) factory(frameType, fn) end)
    end
    function v.SetElementExtent(self, extent) self.elementExtent = math.max(extent, 1) end
    function v.SetElementExtentCalculator(self, fn) self.elementExtent, self.extentCalculator = nil, fn end
    function v.SetElementResetter(self, fn) self.resetter = fn end
    function v.GetStride() return 1 end
    v:SetPadding(top, bottom, left, right, spacing)
    return v
end

local ScrollBoxList = {}

local function Extent(view, i, data)
    if view.elementExtent then return view.elementExtent end
    if view.extentCalculator then return view.extentCalculator(i, data) end
    error("frames.lua: linear view needs SetElementExtent or SetElementExtentCalculator")
end

local function LinearLayout(self)
    local view, dp = self.view, self.dataProvider
    local tops, extents, y = {}, {}, view.padding[1]
    for i = 1, dp and dp:GetSize() or 0 do
        if i > 1 then y = y + view.spacing end
        tops[i], extents[i] = y, Extent(view, i, dp:Find(i))
        y = y + extents[i]
    end
    return tops, extents, y + view.padding[2]
end

local function LinearRange(self)
    local _, _, total = LinearLayout(self)
    return math.max(0, total - self:GetHeight()), total
end

local function LinearRelease(self, frame)
    local view = self.view
    if view.resetter then view.resetter(frame, frame.elementData) end
    frame:Hide()
    frame.elementData, frame.dataIndex = nil, nil
    local pool = view.pools[frame.factoryType]
    pool[#pool + 1] = frame
end

local function LinearRefresh(self, releaseAll)
    local view, dp = self.view, self.dataProvider
    local tops, extents = LinearLayout(self)
    local range = LinearRange(self)
    local offset, h = self:GetScrollPercentage() * range, self:GetHeight()
    local kept, active = {}, {}
    for _, frame in ipairs(self.scrollFrames or {}) do
        local i = frame.dataIndex
        if releaseAll or not tops[i] or tops[i] + extents[i] <= offset or tops[i] >= offset + h then
            LinearRelease(self, frame)
        else
            kept[i] = frame
        end
    end
    local fresh = {}
    for i = 1, #tops do
        if tops[i] + extents[i] > offset and tops[i] < offset + h then
            local frame = kept[i]
            if not frame then
                local data = dp:Find(i)
                local frameType, initializer
                view.elementFactory(function(t, init) frameType, initializer = t, init end, data)
                assert(frameType == "Frame" or frameType == "Button", "frames.lua: unknown frame type " .. tostring(frameType))
                view.pools[frameType] = view.pools[frameType] or {}
                frame = table.remove(view.pools[frameType]) or CreateFrame(frameType, nil, self:GetScrollTarget())
                frame.factoryType, frame.elementData, frame.dataIndex = frameType, data, i
                fresh[#fresh + 1] = { frame, initializer }
            end
            frame:SetHeight(extents[i])
            frame:SetWidth(self:GetWidth() - view.padding[3] - view.padding[4])
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", self, "TOPLEFT", view.padding[3], -(tops[i] - offset))
            frame:Show()
            active[#active + 1] = frame
        end
    end
    for _, f in ipairs(fresh) do
        if f[2] then f[2](f[1], f[1].elementData) end
    end
    self.scrollFrames, self.visibleCount = active, #active
end

local function Rows(self)
    local view, dp = self.view, self.dataProvider
    return dp and view and math.ceil(dp:GetSize() / view.stride) or 0
end

local function Refresh(self)
    local view, dp = self.view, self.dataProvider
    if not (view and dp and view.initializer) then return end
    local want = math.min(dp:GetSize(), view.stride * SCROLL_ROWS)
    self.scrollFrames = self.scrollFrames or {}
    for i = 1, want do
        local frame = self.scrollFrames[i]
        if not frame then
            frame = CreateFrame("Button", nil, self, view.template)
            self.scrollFrames[i] = frame
        end
        frame:Show()
        frame.elementData = dp:Find(i)
        view.initializer(frame, frame.elementData)
        local size = view.elementSize
        if size then
            local col, row = (i - 1) % view.stride, math.floor((i - 1) / view.stride)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", self, "TOPLEFT", view.padding[3] + col * (size[1] + view.hSpacing),
                -(view.padding[1] + row * (size[2] + view.vSpacing)))
        end
    end
    for i = want + 1, #self.scrollFrames do
        self.scrollFrames[i]:Hide()
        self.scrollFrames[i].elementData = nil
    end
    self.visibleCount = want
end

function ScrollBoxList.Init(self, view)
    self.view = view
    if view.linear then return LinearRefresh(self, true) end
    Refresh(self)
end

function ScrollBoxList.SetDataProvider(self, dp, retain)
    local linear = self.view and self.view.linear
    if linear and not self.view.elementFactory then
        error("SetDataProvider() elementFactory was nil. Call SetElementFactory() before setting the data provider.")
    end
    local oldOffset = linear and retain and self:GetScrollPercentage() * LinearRange(self) or 0
    self.dataProvider = dp
    if not retain then self.scrollPercentage = 0 end
    if linear then
        local range = LinearRange(self)
        if retain then self.scrollPercentage = range > 0 and math.min(1, oldOffset / range) or 0 end
        LinearRefresh(self, true)
    else
        Refresh(self)
    end
    Fire(self, "OnLayout")
end

-- The real target is anchored to the box and clipped by it, like a scroll child.
function ScrollBoxList.GetScrollTarget(self)
    if not self.ScrollTarget then
        self.ScrollTarget = CreateFrame("Frame", nil, self)
        self.ScrollTarget:SetAllPoints(self)
        self.scrollChild = self.ScrollTarget
    end
    return self.ScrollTarget
end

function ScrollBoxList.GetDataProvider(self) return self.dataProvider end
function ScrollBoxList.GetDataProviderSize(self) return self.dataProvider and self.dataProvider:GetSize() or 0 end

function ScrollBoxList.ForEachFrame(self, fn)
    for i = 1, self.visibleCount or 0 do fn(self.scrollFrames[i], self.scrollFrames[i].elementData) end
end

function ScrollBoxList.GetVisibleExtentPercentage(self)
    if self.view and self.view.linear then
        local _, total = LinearRange(self)
        return total > 0 and math.min(1, self:GetHeight() / total) or 0
    end
    local rows = Rows(self)
    if rows == 0 then return 0 end
    return SCROLL_ROWS / rows
end

function ScrollBoxList.HasScrollableExtent(self)
    local v = self:GetVisibleExtentPercentage()
    return v > 1e-6 and v < 1 - 1e-6
end

function ScrollBoxList.OnMouseWheel(self, value)
    if self.view and self.view.linear then
        local range = LinearRange(self)
        if range > 0 then self:SetScrollPercentage(self:GetScrollPercentage() + (value < 0 and 1 or -1) * SCROLL_STEP / range) end
        return
    end
    local range = Rows(self) - SCROLL_ROWS
    if range <= 0 then return end
    self:SetScrollPercentage(self:GetScrollPercentage() + (value < 0 and 1 or -1) / range)
end

function ScrollBoxList.GetScrollPercentage(self) return self.scrollPercentage or 0 end

function ScrollBoxList.SetScrollPercentage(self, pct)
    pct = math.max(0, math.min(1, pct))
    if pct == self:GetScrollPercentage() then return end
    self.scrollPercentage = pct
    if self.view and self.view.linear then LinearRefresh(self) end
    Fire(self, "OnScroll", pct, self:GetVisibleExtentPercentage(), 0)
end

function ScrollBoxList.ScrollToElementDataIndex(self, index)
    if self.view and self.view.linear then
        local tops = LinearLayout(self)
        local range = LinearRange(self)
        if tops[index] and range > 0 then self:SetScrollPercentage(tops[index] / range) end
        return
    end
    local view = self.view
    local range = Rows(self) - SCROLL_ROWS
    if not view or range <= 0 then return end
    local row = math.ceil(index / view.stride) - 1
    self:SetScrollPercentage(row / range)
end

function ScrollBoxList.RegisterCallback(self, event, fn, owner)
    self.callbacks = self.callbacks or {}
    self.callbacks[event] = self.callbacks[event] or {}
    table.insert(self.callbacks[event], { fn = fn, owner = owner })
end

function ScrollBoxList.UnregisterCallback(self, event, owner)
    local list = self.callbacks and self.callbacks[event] or {}
    for i = #list, 1, -1 do
        if list[i].owner == owner then table.remove(list, i) end
    end
end

function ScrollBoxList.TriggerEvent(self, event, ...) Fire(self, event, ...) end

function F.Install()
    if state.restore then error("frames.lua: Install called again before Restore", 2) end
    local saved = {}
    local function Set(name, value)
        if saved[name] == nil then saved[name] = { value = rawget(_G, name) } end
        _G[name] = value
    end
    env = {
        frames = {}, timers = {}, tickers = {}, clock = 0, seq = 0, combat = false, atlases = {},
        tooltip = { shown = false, lines = {}, points = {}, scale = 1 },
    }
    function env.Fire(frame, script, ...)
        local fn = frame.scripts[script]
        if not fn then return end
        if (script == "OnEnter" or script == "OnLeave") and frame.enabled == false and not frame.motionWhileDisabled then return end
        if script == "OnEnter" then frame.mouseOver = true elseif script == "OnLeave" then frame.mouseOver = false end
        return fn(frame, ...)
    end
    function env.FireEvent(event, ...)
        for _, f in ipairs(env.frames) do
            if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
        end
    end
    function env.RunTimers(seconds)
        local limit = seconds and env.clock + seconds
        local t = NextDue(limit)
        while t do
            env.clock = math.max(env.clock, t.due)
            t.fn()
            t = NextDue(limit)
        end
        if limit then env.clock = math.max(env.clock, limit) end
    end
    function env.Restore()
        for name, s in pairs(saved) do _G[name] = s.value end
        saved = {}
        state.restore = nil
    end
    state.restore = env.Restore
    Set("CreateFrame", function(kind, name, parent, template)
        local o = New(kind, name, parent, template)
        if template and template:find("BackdropTemplate") then Mix(o, Backdrop) end
        if template == "UIMenuButtonStretchTemplate" then
            o.Text = o:CreateFontString(nil, "OVERLAY")
            o.Text:SetPoint("CENTER", o, "CENTER", 0, -1)
        end
        if template == "UIPanelButtonTemplate" then
            for _, k in ipairs({ "Left", "Middle", "Right" }) do o[k] = o:CreateTexture(nil, "BACKGROUND") end
            o.Text = o:CreateFontString(nil, "OVERLAY")
        end
        if template == "WowScrollBoxList" then Mix(o, ScrollBoxList) end
        if template == "SearchBoxTemplate" then
            for _, k in ipairs({ "Left", "Middle", "Right" }) do o[k] = o:CreateTexture(nil, "BACKGROUND") end
            o.searchIcon = o:CreateTexture(nil, "OVERLAY")
            o.Instructions = o:CreateFontString(nil, "ARTWORK")
            o.clearButton = New("Button", nil, o)
            o.clearButton:Hide()
            local function Clear(self) self:ClearFocus() end
            o.scripts.OnTextChanged = function(self)
                self.Instructions:SetShown((self:GetText() or "") == "")
                self.clearButton:SetShown(self:HasFocus() or (self:GetText() or "") ~= "")
            end
            o.scripts.OnEscapePressed = Clear
            o.scripts.OnEnterPressed = Clear
            o.clearButton.scripts.OnClick = function(self)
                local box = self:GetParent()
                box:SetText("")
                box:ClearFocus()
                box.scripts.OnTextChanged(box, false)
            end
        end
        env.frames[#env.frames + 1] = o
        if name then Set(name, o) end
        return o
    end)
    local root = New("Frame", "UIParent")
    root.width, root.height = 1920, 1080
    Set("UIParent", root)
    Set("GameTooltip", Tooltip())
    Set("C_Timer", {
        After = function(delay, fn) AddTimer(delay, fn) end,
        NewTimer = function(delay, fn)
            local handle = { cancelled = false }
            function handle.Cancel() handle.cancelled = true end
            function handle.IsCancelled() return handle.cancelled end
            AddTimer(delay, function() if not handle.cancelled then fn(handle) end end)
            return handle
        end,
        NewTicker = function(delay, fn)
            local handle = { delay = delay, fn = fn, cancelled = false }
            function handle.Cancel() handle.cancelled = true end
            env.tickers[#env.tickers + 1] = handle
            return handle
        end,
    })
    Set("CreateDataProvider", DataProvider)
    Set("CreateScrollBoxListGridView", GridView)
    Set("CreateScrollBoxListLinearView", LinearView)
    Set("ScrollBoxListMixin", { Event = { OnScroll = "OnScroll", OnSizeChanged = "OnSizeChanged", OnAllowScrollChanged = "OnAllowScrollChanged", OnLayout = "OnLayout", OnDataProviderReassigned = "OnDataProviderReassigned" } })
    Set("ScrollUtil", { InitScrollBoxListWithScrollBar = function(scrollBox, scrollBar, view)
        scrollBox.scrollBar = scrollBar
        scrollBox:Init(view)
        scrollBar:Init(scrollBox:GetVisibleExtentPercentage(), 0)
    end })
    Set("InCombatLockdown", function() return env.combat end)
    Set("C_Texture", { GetAtlasInfo = function(name) return env.atlases[name] end })
    return env
end

return F
