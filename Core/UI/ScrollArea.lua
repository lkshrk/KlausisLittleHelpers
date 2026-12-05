local _, ns = ...
local UI = ns.UI

local THUMB_W = 4
local THUMB_MIN_H = 20
local DEFAULT_STEP = 40

local function MaxScroll(area)
    return math.max(0, area.contentHeight - area:GetHeight())
end

local function UpdateThumb(area)
    local h, total = area:GetHeight(), area.contentHeight
    if total <= h or h <= 0 then
        area.thumb:Hide()
        return
    end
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
