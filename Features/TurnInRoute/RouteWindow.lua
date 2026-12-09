local _, ns = ...
local UI, RR, RW = ns.UI, ns.RouteRows, ns.RouteWindow
function RW.Create(opts)
    opts = opts or {}
    local frame = UI.Window({ name = 'KLHTurnInRouteWindow', title = 'Quest Route', settingsKey = 'TurnInRoute', width = 270,
        titleHeight = 26, keyboard = false, defaultPoint = { 'TOPRIGHT', 'TOPRIGHT', -80, -260 },
        closeTooltip = 'Hide the window. The route keeps going.', onSettings = opts.onSettings })
    local w = { frame = frame, blocks = {} }
    local banner = CreateFrame('Frame', nil, frame.body); w.banner = banner
    banner:SetHeight(24); banner:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 8, -4); banner:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', -8, -4)
    UI.Solid(banner, 'BACKGROUND', unpack(UI.Palette.bg)):SetAllPoints(); UI.Border(banner, unpack(UI.Palette.line)); UI.SkinPanel(banner, { inset = true })
    banner.icon = banner:CreateTexture(nil, 'ARTWORK'); banner.icon:SetSize(16, 16); banner.icon:SetPoint('TOPLEFT', banner, 'TOPLEFT', 6, -3); UI.Textures.Apply(banner.icon, 'dungeon')
    banner.text = UI.Style.Text(banner, 'small', 'gold'); banner.text:SetPoint('LEFT', banner, 'LEFT', 28, 0); banner.text:SetWordWrap(false)
    local scroll = UI.ScrollArea(frame.body, { step = 40 }); w.scroll = scroll
    scroll:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 0, -4); scroll:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', 0, -4)
    local footer = CreateFrame('Frame', nil, frame.body); footer:SetHeight(31); footer:SetPoint('BOTTOMLEFT', frame.body, 'BOTTOMLEFT'); footer:SetPoint('BOTTOMRIGHT', frame.body, 'BOTTOMRIGHT')
    local rule = UI.Solid(footer, 'BORDER', unpack(UI.Palette.lineSoft)); rule:SetHeight(1); rule:SetPoint('TOPLEFT', footer, 'TOPLEFT', 8, 0); rule:SetPoint('TOPRIGHT', footer, 'TOPRIGHT', -8, 0)
    w.count = UI.Style.Text(footer, 'small', 'grey'); w.count:SetPoint('LEFT', footer, 'LEFT', 8, 0)
    w.stop = UI.Style.Button(footer, { text = 'Stop', width = 56, height = 22, onClick = opts.onStop, tooltip = function() return w.stopTip and RR.ActionTip('Stop the route', w.stopTip) end })
    w.stop:SetPoint('RIGHT', footer, 'RIGHT', -8, 0)
    w.refresh = UI.Style.Button(footer, { text = 'Refresh', width = 72, height = 22, onClick = opts.onRefresh, tooltip = function() return w.refreshTip and RR.ActionTip('Refresh', w.refreshTip) end })
    local message = CreateFrame('Frame', nil, scroll.content); w.message = message
    message:SetPoint('TOPLEFT', scroll.content, 'TOPLEFT'); message:SetPoint('TOPRIGHT', scroll.content, 'TOPRIGHT')
    message.icon = message:CreateTexture(nil, 'ARTWORK'); message.icon:SetSize(20, 19); message.icon:SetPoint('TOPLEFT', message, 'TOPLEFT', 6, -8); UI.Textures.Apply(message.icon, 'checkmark')
    message.title = UI.Style.Text(message, 'body'); message.title:SetPoint('TOPLEFT', message, 'TOPLEFT', 34, -8)
    message.text = UI.Style.Text(message, 'small', 'grey'); message.text:SetWordWrap(true)
    function w:Render(view)
        self.refreshTip, self.stopTip = view.refreshTip, view.stopTip
        banner:SetShown(view.banner ~= nil); banner.text:SetText(view.banner or '')
        scroll:ClearAllPoints(); local inset = view.banner and 32 or 4
        scroll:SetPoint('TOPLEFT', frame.body, 'TOPLEFT', 0, -inset); scroll:SetPoint('TOPRIGHT', frame.body, 'TOPRIGHT', 0, -inset)
        self.count:SetShown(view.state == 'active'); self.count:SetText(view.count or '')
        self.count:SetWidth(frame.width - 8 - 8 - self.stop:GetWidth() - 4 - self.refresh:GetWidth() - 4)
        for _, text in ipairs({ view.shortCount, view.leftOutText }) do
            if UI.IsCut(self.count) then self.count:SetText(text) end
        end
        self.stop:SetShown(view.state == 'active'); self.refresh:ClearAllPoints()
        if view.state == 'active' then self.refresh:SetPoint('RIGHT', self.stop, 'LEFT', -4, 0)
        else self.refresh:SetPoint('RIGHT', footer, 'RIGHT', -8, 0) end
        local y, currentTop, currentBottom = 0, nil, nil
        local blocks = view.strip and RR.Strip(view) or view.blocks
        for i, block in ipairs(blocks) do
            local b = self.blocks[i] or RW.Leg(scroll.content, opts); self.blocks[i] = b
            b:ClearAllPoints(); b:SetPoint('TOPLEFT', scroll.content, 'TOPLEFT', 0, -y); b:Show()
            local h = b:Update(block, 262, { first = i == 1, guidance = view.guidance, paused = view.paused, words = view.words, sourceOf = view.sourceOf })
            if block.current then currentTop, currentBottom = y, y + h end
            y = y + h
        end
        for i = #blocks + 1, #self.blocks do self.blocks[i]:Hide() end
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
        if currentTop then scroll:SetScroll(RR.ScrollTo(currentTop, currentBottom, scroll:GetScroll(), viewHeight))
        elseif view.state ~= 'active' then scroll:SetScroll(0) end
    end
    local titleButton = CreateFrame('Button', nil, frame.titleBar); w.titleButton = titleButton
    titleButton:SetHeight(frame.titleBar.height); titleButton:SetPoint('CENTER', frame.title, 'CENTER', 0, 0)
    titleButton:RegisterForDrag('LeftButton'); UI.HoverWash(titleButton)
    titleButton:SetScript('OnDragStart', function() frame.titleBar:GetScript('OnDragStart')(frame.titleBar) end)
    titleButton:SetScript('OnDragStop', function() frame.titleBar:GetScript('OnDragStop')(frame.titleBar) end)
    titleButton:SetScript('OnClick', function() if ns.Hub then ns.Hub.Open('route') end end)
    titleButton:SetScript('OnEnter', function(self)
        UI.ShowLinesTooltip(self, { { left = 'Open the route', gold = true }, { left = 'Shows every stop and what you can add.', grey = true } })
    end)
    titleButton:SetScript('OnLeave', UI.HideTooltip)
    local function FitTitle() titleButton:SetWidth(math.max(20, UI.TextWidth(frame.title))) end
    function w:SetTitle(text) frame.title:SetText(text); FitTitle() end
    FitTitle()
    function w:Show() frame:Show() end
    function w:Hide() frame:Hide() end
    function w:IsShown() return frame:IsShown() end
    return w
end
