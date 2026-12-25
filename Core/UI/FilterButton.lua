local _, ns = ...
local UI = ns.UI

local PAD, ARROW, ARROW_GAP = 24, 12, 4

local function Choices(b)
    local list = b.choices
    if type(list) == "function" then list = list() end
    return list or {}
end

local function Find(b, key)
    local first
    for _, c in ipairs(Choices(b)) do
        if not c.divider then
            if c.key == key then return c end
            first = first or c
        end
    end
    return not b.strict and first or nil
end

local function ButtonText(b, c)
    if not c then return b.label end
    return c.button or (b.label .. ": " .. (c.short or c.text))
end

local function Widest(b)
    local widest = 0
    for _, c in ipairs(Choices(b)) do
        if not c.divider then
            b.measure:SetText(ButtonText(b, c))
            widest = math.max(widest, UI.TextWidth(b.measure))
        end
    end
    return widest
end

local function Needed(b)
    local label = b:GetFontString()
    if label then UI.Style.MatchFont(b.measure, label) end
    return Widest(b) + PAD + (b.arrow and ARROW + ARROW_GAP or 0)
end

local function Place(b, needed)
    local label = b:GetFontString()
    local arrow = b.arrow and ARROW + ARROW_GAP or 0
    local width = math.max(b.minWidth, math.min(b.maxWidth, needed))
    b:SetWidth(width)
    if b.arrow then
        local w, h = UI.Textures.DrawDims("dropdownArrow", ARROW)
        b.arrow:SetShown(UI.Textures.Apply(b.arrow, "dropdownArrow") and true or false)
        b.arrow:SetSize(w, h)
        b.arrow:SetAlpha(UI.IDLE_ALPHA)
    end
    if not label then return end
    label:SetJustifyH("CENTER")
    label:SetWidth(math.min(UI.TextWidth(label), width - PAD - arrow))
    label:ClearAllPoints()
    label:SetPoint("CENTER", b, "CENTER", -arrow / 2, 0)
end

local function Fit(b)
    local needed = Needed(b)
    for _, other in ipairs(b.group or {}) do
        if other ~= b then needed = math.max(needed, Needed(other)) end
    end
    for _, other in ipairs(b.group or {}) do
        if other ~= b then Place(other, needed) end
    end
    Place(b, needed)
end

function UI.FilterButton(parent, opts)
    local b
    b = UI.Style.Button(parent, { text = opts.label, width = opts.min or PAD, template = "UIMenuButtonStretchTemplate",
        onClick = function(self) b:Open(self) end })
    b.label, b.choices, b.minWidth, b.maxWidth = opts.label, opts.choices, opts.min or 0, opts.max or math.huge
    b.bandDropdown, b.strict, b.Needed = true, opts.strict, Needed
    if type(opts.group) == "table" then
        b.group = opts.group
        b.group[#b.group + 1] = b
    end
    local label = b:GetFontString()
    if label then
        label:SetWordWrap(false)
        UI.SkinFont(label)
    end
    b.measure = UI.Style.Text(b, "body")
    b.measure:Hide()
    if opts.arrow then
        b.arrow = UI.Style.ButtonFace(b, function() Fit(b) end):CreateTexture(nil, "OVERLAY")
        b.arrow:SetPoint("RIGHT", b, "RIGHT", -PAD / 2, 0)
    end
    b:HookScript("OnEnter", function(self)
        local chosen = Find(self, self.filterKey)
        local lines = { { left = self.label, gold = true }, { left = chosen and chosen.text or "", grey = true } }
        if opts.detail then
            local detail = opts.detail(self.filterKey)
            if detail then lines[#lines + 1] = { left = detail, grey = true } end
        end
        UI.ShowLinesTooltip(self, lines)
    end)

    function b:Open(anchor)
        local items = {}
        for _, c in ipairs(Choices(self)) do
            items[#items + 1] = c.divider and { divider = true } or { text = c.text, right = c.right, isActive = c.key == self.filterKey,
                disabled = c.disabled, onClick = function() opts.onPick(c.key) end }
        end
        UI.DropdownMenu(anchor, items)
    end

    function b:SetState(key)
        local chosen = Find(self, key)
        self.filterKey = chosen and chosen.key
        self:SetText(ButtonText(self, chosen))
        Fit(self)
    end

    if not opts.arrow then UI.OnLooksChanged(function() if b.filterKey then Fit(b) end end) end
    return b
end
