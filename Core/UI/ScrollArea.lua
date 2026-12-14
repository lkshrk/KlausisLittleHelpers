local _, ns = ...
local UI = ns.UI

local THUMB_W = 4
local THUMB_MIN_H = 20
local DEFAULT_STEP = 40

local function MaxScroll(area)
    return math.max(0, area.contentHeight - area:GetHeight())
end

local function CursorY(frame)
    if type(_G.GetCursorPosition) ~= "function" then return nil end
    local _, y = _G.GetCursorPosition()
    local scale = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    if type(y) ~= "number" or type(scale) ~= "number" or scale <= 0 then return nil end
    return y / scale
end

local function StopDrag(area)
    area.drag = nil
    area.track:SetScript("OnUpdate", nil)
end

local function Drag(area)
    local drag, y = area.drag, CursorY(area.track)
    local travel = area:GetHeight() - area.thumb:GetHeight()
    if not drag or not y or travel <= 0 then return end
    local before = area.offset
    area:SetScroll(drag.offset + (drag.y - y) / travel * MaxScroll(area))
    if area.offset ~= before and area.onScroll then area.onScroll() end
end

local function Press(area, button)
    local y, most = CursorY(area.track), MaxScroll(area)
    if button ~= "LeftButton" or not y or most <= 0 then return end
    local top = area.track.GetTop and area.track:GetTop()
    if type(top) == "number" then
        local h, thumbH = area:GetHeight(), area.thumb:GetHeight()
        local thumbTop = area.offset / most * (h - thumbH)
        local page = (top - y < thumbTop and -h) or (top - y > thumbTop + thumbH and h) or nil
        if page then
            area:SetScroll(area.offset + page)
            if area.onScroll then area.onScroll() end
            return
        end
    end
    area.drag = { y = y, offset = area.offset }
    area.track:SetScript("OnUpdate", function() Drag(area) end)
end

local function UpdateThumb(area)
    local h, total = area:GetHeight(), area.contentHeight
    if total <= h or h <= 0 then
        area.thumb:Hide()
        area.track:Hide()
        StopDrag(area)
        return
    end
    area.track:Show()
    local thumbH = math.max(THUMB_MIN_H, h * h / total)
    local ratio = area.offset / (total - h)
    area.thumb:SetHeight(thumbH)
    area.thumb:ClearAllPoints()
    area.thumb:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, -ratio * (h - thumbH))
    area.thumb:Show()
end

local function Methods(area)
    function area:ContentWidth()
        return math.max(0, self:GetWidth() - self.gutter)
    end

    function area:GetScroll()
        return self.offset
    end

    function area:SetScroll(v)
        v = math.max(0, math.min(v or 0, MaxScroll(self)))
        self.offset = v
        self.scroll:SetVerticalScroll(v)
        UpdateThumb(self)
    end

    function area:ScrollToTop()
        self:SetScroll(0)
    end

    function area:SetContentHeight(h)
        self.contentHeight = h
        self.content:SetHeight(h)
        self:SetScroll(self.offset)
    end

    function area:Acquire(kind, factory)
        local pool = self.pools[kind]
        if not pool then
            pool = { free = {}, all = {} }
            self.pools[kind] = pool
        end
        local frame = table.remove(pool.free)
        if not frame then
            frame = factory(self.content)
            pool.all[#pool.all + 1] = frame
        end
        frame:ClearAllPoints()
        frame:Show()
        return frame
    end

    function area:ReleaseAll()
        for _, pool in pairs(self.pools) do
            pool.free = {}
            for i = #pool.all, 1, -1 do
                pool.all[i]:Hide()
                pool.free[#pool.free + 1] = pool.all[i]
            end
        end
    end
end

function UI.ScrollArea(parent, opts)
    opts = opts or {}
    local step = opts.step or DEFAULT_STEP
    local area = CreateFrame("Frame", nil, parent)
    area.offset, area.contentHeight, area.pools = 0, 0, {}
    area.gutter = opts.gutter or THUMB_W * 2
    area.scroll = CreateFrame("ScrollFrame", nil, area)
    area.scroll:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    area.scroll:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", -area.gutter, 0)
    area.content = CreateFrame("Frame", nil, area.scroll)
    area.content:SetPoint("TOPLEFT", area.scroll, "TOPLEFT", 0, 0)
    area.scroll:SetScrollChild(area.content)
    area.thumb = UI.Solid(area, "OVERLAY", UI.Palette.line[1], UI.Palette.line[2], UI.Palette.line[3], 1)
    area.thumb:SetWidth(THUMB_W)
    area.thumb:Hide()
    area.track = CreateFrame("Frame", nil, area)
    area.track:SetPoint("TOPRIGHT", area, "TOPRIGHT", 0, 0)
    area.track:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 0, 0)
    area.track:SetWidth(area.gutter)
    area.track:EnableMouse(true)
    area.track:Hide()
    area.track:SetScript("OnMouseDown", function(_, button) Press(area, button) end)
    area.track:SetScript("OnMouseUp", function() StopDrag(area) end)
    area.track:SetScript("OnHide", function() StopDrag(area) end)
    area.onScroll = opts.onWheel
    Methods(area)

    area.scroll:EnableMouseWheel(true)
    area.scroll:SetScript("OnMouseWheel", function(_, delta)
        area:SetScroll(area.offset - delta * step)
        if opts.onWheel then opts.onWheel() end
    end)
    area:SetScript("OnSizeChanged", function(self)
        self.content:SetWidth(self:ContentWidth())
        self:SetScroll(self.offset)
    end)
    return area
end
