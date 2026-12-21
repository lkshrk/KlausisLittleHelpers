local _, ns = ...
local UI = ns.UI

local THUMB_W, THUMB_MIN_H = 4, 20
local WIDTH = THUMB_W * 2

local function CursorY(frame)
    if type(_G.GetCursorPosition) ~= "function" then return nil end
    local _, y = _G.GetCursorPosition()
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    if type(y) ~= "number" or type(scale) ~= "number" or scale <= 0 then return nil end
    return y / scale
end

local function Visible(box)
    local v = box:GetVisibleExtentPercentage()
    return type(v) == "number" and math.min(math.max(v, 0), 1) or 1
end

local function StopDrag(bar)
    bar.drag = nil
    bar:SetScript("OnUpdate", nil)
end

local function Update(bar)
    local box = bar.box
    local h, visible = bar:GetHeight(), Visible(box)
    if not box:HasScrollableExtent() or h <= 0 then
        StopDrag(bar)
        bar:Hide()
        return
    end
    bar:Show()
    local thumbH = math.max(THUMB_MIN_H, h * visible)
    bar.thumb:SetHeight(thumbH)
    bar.thumb:ClearAllPoints()
    bar.thumb:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -box:GetScrollPercentage() * (h - thumbH))
end

local function Scroll(bar, pct)
    bar.box:SetScrollPercentage(math.max(0, math.min(1, pct)))
    Update(bar)
end

local function Drag(bar)
    local drag, y = bar.drag, CursorY(bar)
    local travel = bar:GetHeight() - bar.thumb:GetHeight()
    if not drag or not y or travel <= 0 then return end
    Scroll(bar, drag.pct + (drag.y - y) / travel)
end

local function Press(bar, button)
    local box = bar.box
    local y, visible = CursorY(bar), Visible(box)
    if button ~= "LeftButton" or not y or not box:HasScrollableExtent() then return end
    local top = bar.GetTop and bar:GetTop()
    if type(top) == "number" then
        local h, thumbH, pct = bar:GetHeight(), bar.thumb:GetHeight(), box:GetScrollPercentage()
        local thumbTop = pct * (h - thumbH)
        local page = visible / (1 - visible)
        local step = (top - y < thumbTop and -page) or (top - y > thumbTop + thumbH and page) or nil
        if step then
            Scroll(bar, pct + step)
            return
        end
    end
    bar.drag = { y = y, pct = box:GetScrollPercentage() }
    bar:SetScript("OnUpdate", Drag)
end

local function New(owner, box)
    local bar = CreateFrame("Frame", nil, owner)
    bar.box = box
    bar:SetPoint("TOPRIGHT", owner, "TOPRIGHT", 0, 0)
    bar:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", 0, 0)
    bar:SetWidth(WIDTH)
    local c = UI.Palette.line
    bar.track = UI.Solid(bar, "BACKGROUND", c[1], c[2], c[3], UI.TRACK_ALPHA)
    bar.track:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    bar.track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    bar.track:SetWidth(THUMB_W)
    bar.thumb = UI.Solid(bar, "OVERLAY", c[1], c[2], c[3], 1)
    bar.thumb:SetWidth(THUMB_W)
    bar.Update = Update
    bar:EnableMouse(true)
    bar:SetScript("OnMouseDown", Press)
    bar:SetScript("OnMouseUp", StopDrag)
    bar:SetScript("OnHide", StopDrag)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", function(_, delta) box:OnMouseWheel(delta) end)
    bar:Hide()
    -- ScrollUtil's binder needs a Blizzard ScrollBar mixin, so the KLH bar listens to the box itself.
    local events = _G.ScrollBoxListMixin.Event
    for _, event in ipairs({ "OnScroll", "OnLayout", "OnSizeChanged", "OnAllowScrollChanged" }) do
        box:RegisterCallback(events[event], function() Update(bar) end, bar)
    end
    return bar
end

UI.ScrollBar = setmetatable({ WIDTH = WIDTH }, { __call = function(_, ...) return New(...) end })
