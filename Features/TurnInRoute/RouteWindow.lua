local _, ns = ...
local UI, RR, RW = ns.UI, ns.RouteRows, ns.RouteWindow
function RW.Create(opts)
    opts = opts or {}
    local attached, side, placement, reopen, dragVersion, dragging = nil, nil, 0, nil, 0, false
    local detachedLeft, detachedTop
    local frame = UI.Window({ name = 'KLHTurnInRouteWindow', title = 'Quest Route', settingsKey = 'TurnInRoute', width = 270,
        onDragStart = function() attached, side, placement, reopen, dragVersion, dragging = nil, nil, placement + 1, nil, dragVersion + 1, true end,
        onDragStop = function() dragging = false end,
        titleHeight = 26, keyboard = false, defaultPoint = { 'TOPRIGHT', 'TOPRIGHT', -80, -260 },
        closeTooltip = 'Hide the window. The route keeps going.', onSettings = opts.onSettings })
    local w = { frame = frame, blocks = {} }
    local banner = CreateFrame('Frame', nil, frame.body); w.banner = banner
    banner:SetHeight(24); banner:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 8, -4); banner:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', -8, -4)
    UI.Solid(banner, 'BACKGROUND', unpack(UI.Palette.bg)):SetAllPoints(); UI.Border(banner, unpack(UI.Palette.line)); UI.SkinPanel(banner, { inset = true })
    banner.icon = banner:CreateTexture(nil, 'ARTWORK'); banner.icon:SetSize(16, 16); banner.icon:SetPoint('TOPLEFT', banner, 'TOPLEFT', 6, -3); UI.Textures.Apply(banner.icon, 'dungeon')
    banner.text = UI.Style.Font(banner, 'GameFontNormalSmall', 'gold'); banner.text:SetPoint('LEFT', banner, 'LEFT', 28, 0); banner.text:SetWordWrap(false)
    local scroll = UI.ScrollArea(frame.body, { step = 40 }); w.scroll = scroll
    scroll:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 0, -4); scroll:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', 0, -4)
    local footer = CreateFrame('Frame', nil, frame.body); footer:SetHeight(31); footer:SetPoint('BOTTOMLEFT', frame.body, 'BOTTOMLEFT'); footer:SetPoint('BOTTOMRIGHT', frame.body, 'BOTTOMRIGHT')
    local rule = UI.Solid(footer, 'BORDER', unpack(UI.Palette.lineSoft)); rule:SetHeight(1); rule:SetPoint('TOPLEFT', footer, 'TOPLEFT', 8, 0); rule:SetPoint('TOPRIGHT', footer, 'TOPRIGHT', -8, 0)
    w.count = UI.Style.Text(footer, 'muted'); w.count:SetPoint('LEFT', footer, 'LEFT', 8, 0)
    w.stop = UI.Style.Button(footer, { text = 'Stop', width = 56, height = 22, onClick = opts.onStop, tooltip = function() return w.stopTip end })
    w.stop:SetPoint('RIGHT', footer, 'RIGHT', -8, 0)
    w.refresh = UI.Style.Button(footer, { text = 'Refresh', width = 72, height = 22, onClick = opts.onRefresh, tooltip = function() return w.refreshTip end })
    local message = CreateFrame('Frame', nil, scroll.content); w.message = message
    message:SetPoint('TOPLEFT', scroll.content, 'TOPLEFT'); message:SetPoint('TOPRIGHT', scroll.content, 'TOPRIGHT')
    message.icon = message:CreateTexture(nil, 'ARTWORK'); message.icon:SetSize(20, 19); message.icon:SetPoint('TOPLEFT', message, 'TOPLEFT', 6, -8); UI.Textures.Apply(message.icon, 'checkmark')
    message.title = UI.Style.Text(message, 'body'); message.title:SetPoint('TOPLEFT', message, 'TOPLEFT', 34, -8)
    message.text = UI.Style.Text(message, 'muted'); message.text:SetWordWrap(true)
    function w:Render(view, renderOpts)
        renderOpts = renderOpts or {}
        self.refreshTip, self.stopTip = view.refreshTip, view.stopTip
        banner:SetShown(view.banner ~= nil); banner.text:SetText(view.banner or '')
        scroll:ClearAllPoints(); local inset = view.banner and 32 or 4
        scroll:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 0, -inset); scroll:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', 0, -inset)
        self.count:SetShown(view.state == 'active'); self.count:SetText(view.count or '')
        self.stop:SetShown(view.state == 'active'); self.refresh:ClearAllPoints()
        if view.state == 'active' then self.refresh:SetPoint('RIGHT', self.stop, 'LEFT', -4, 0)
        else self.refresh:SetPoint('RIGHT', footer, 'RIGHT', -8, 0) end
        local y, currentTop, currentBottom = 0, nil, nil
        for i, block in ipairs(view.blocks) do
            local b = self.blocks[i] or RW.Leg(scroll.content, opts); self.blocks[i] = b
            b:ClearAllPoints(); b:SetPoint('TOPLEFT', scroll.content, 'TOPLEFT', 0, -y); b:Show()
            local h = b:Update(block, 262, { first = i == 1, tomtom = renderOpts.tomtom, paused = view.paused })
            if block.current then currentTop, currentBottom = y, y + h end
            y = y + h
        end
        for i = #view.blocks + 1, #self.blocks do self.blocks[i]:Hide() end
        message:SetShown(view.state ~= 'active')
        if view.message then
            local title = view.message.title
            message.icon:SetShown(title ~= nil); message.title:SetShown(title ~= nil); message.title:SetText(title or '')
            message.text:SetText(view.message.text); message.text:ClearAllPoints(); message.text:SetWidth(228)
            local titleHeight = title and 18 or 0
            message.text:SetPoint('TOPLEFT', message, 'TOPLEFT', title and 34 or 8, -(8 + titleHeight + (title and 4 or 0)))
            y = 8 + titleHeight + (title and 4 or 0) + message.text:GetStringHeight() + 8; message:SetHeight(y)
        end
        local content = y + (view.banner and 28 or 0)
        local height = RR.WindowHeight(content, UIParent:GetHeight()); frame:SetHeight(height)
        local viewHeight = math.max(0, height - 26 - inset - 4 - 31)
        scroll:SetHeight(viewHeight); scroll:SetWidth(270); scroll:SetContentHeight(y)
        if currentTop then scroll:SetScroll(RR.ScrollTo(currentTop, currentBottom, scroll:GetScroll(), viewHeight)) end
    end
    local function Position()
        if not attached then return end
        local left, right = attached:GetLeft(), attached:GetRight()
        if not left or not right then return end
        local scale = attached.GetEffectiveScale and attached:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1
        local nextSide = right * scale + frame:GetWidth() <= UIParent:GetWidth() and 'right' or 'left'
        if nextSide == 'left' and left * scale < frame:GetWidth() and UIParent:GetWidth() - right * scale > left * scale then nextSide = 'right' end
        if side == nextSide then return end
        side = nextSide
        frame:ClearAllPoints()
        if side == 'right' then frame:SetPoint('TOPLEFT', attached, 'TOPRIGHT', 0, 0)
        else frame:SetPoint('TOPRIGHT', attached, 'TOPLEFT', 0, 0) end
    end
    function w:Attach(parent, reattaching)
        attached, side, placement, reopen = parent, nil, placement + 1, nil
        local generation = placement
        UI.Defer('KLH_RoutePlacement', function()
            if generation ~= placement or not attached or not attached:IsShown() then return end
            if reattaching and (not w:IsShown() or not opts.canReattach or not opts.canReattach()) then
                w:Detach(true, detachedLeft, detachedTop)
                return
            end
            Position()
            detachedLeft, detachedTop = nil, nil
        end)
        if not parent.klhRoutePlacementHook then
            parent.klhRoutePlacementHook = true
            parent:HookScript('OnHide', function()
                if attached == parent then w:Detach(true); reopen = parent end
            end)
            parent:HookScript('OnShow', function()
                if reopen == parent and w:IsShown() then
                    reopen = nil
                    if opts.canReattach and opts.canReattach() then w:Attach(parent, true) end
                end
            end)
        end
    end
    function w:Detach(keepPosition, left, top)
        if keepPosition then
            left, top = left or detachedLeft or frame:GetLeft(), top or detachedTop or frame:GetTop()
            detachedLeft, detachedTop = left, top
        else
            detachedLeft, detachedTop = nil, nil
        end
        attached, side, placement, reopen = nil, nil, placement + 1, nil
        if dragging then return end
        local generation = placement
        UI.Defer('KLH_RoutePlacement', function()
            if generation ~= placement or dragging then return end
            if keepPosition and left and top then
                frame:ClearAllPoints()
                frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', left, top)
            elseif not keepPosition then
                frame:RestorePosition()
            end
        end)
    end
    frame:HookScript('OnUpdate', function() if attached and not (_G.InCombatLockdown and _G.InCombatLockdown()) then Position() end end)
    frame:HookScript('OnShow', function()
        local parent = reopen
        if parent and parent:IsShown() then
            reopen = nil
            if opts.canReattach and opts.canReattach() then w:Attach(parent, true) end
        end
    end)
    function w:PlacementIntent() return dragVersion end
    function w:Show() frame:Show() end
    function w:Hide() frame:Hide() end
    function w:IsShown() return frame:IsShown() end
    return w
end
