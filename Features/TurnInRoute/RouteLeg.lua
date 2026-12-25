local _, ns = ...
local UI, RR = ns.UI, ns.RouteRows
local RW = {}
ns.RouteWindow = RW
local function font(parent, role, color)
    local f = UI.Style.Text(parent, role, color)
    f:SetWordWrap(false)
    return f
end
local function line(parent, y, height)
    parent:ClearAllPoints()
    parent:SetPoint('TOPLEFT', parent:GetParent(), 'TOPLEFT', 30, -y)
    parent:SetPoint('TOPRIGHT', parent:GetParent(), 'TOPRIGHT', -8, -y)
    parent:SetHeight(height)
end
local function texture(parent, name, size, x, y)
    local t = parent:CreateTexture(nil, 'ARTWORK')
    t:SetSize(size, size); t:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, -y)
    UI.Textures.Apply(t, name)
    return t
end
local function PaintFill(fill, current)
    local r, g, b = 1, 1, 1
    if current then r, g, b = UI.Accent() end
    fill:SetColorTexture(r, g, b, current and UI.SELECTED_ALPHA or UI.HOVER_ALPHA)
    fill:SetShown(current)
end
function RW.Leg(parent, handlers)
    local b = CreateFrame('Button', nil, parent)
    b.steps, b.quests = {}, {}
    b.hl = UI.Solid(b, 'BACKGROUND', 1, 1, 1, UI.HOVER_ALPHA)
    b.hl:SetPoint('TOPLEFT', b, 'TOPLEFT', 0, -1); b.hl:SetPoint('BOTTOMRIGHT', b, 'BOTTOMRIGHT', 0, 0)
    b.divider = UI.Fill(b, 'BORDER', 'lineSoft')
    b.divider:SetHeight(1); b.divider:SetPoint('TOPLEFT', b, 'TOPLEFT', 8, 0); b.divider:SetPoint('TOPRIGHT', b, 'TOPRIGHT', -8, 0)
    b.stopIcon = texture(b, 'questActive', 16, 8, 0)
    b.number = font(b, 'body', 'gold')
    b.npc = font(b, 'body')
    b.zone = font(b, 'small', 'grey')
    b.hint = font(b, 'small'); b.hint:SetWordWrap(true); b.hint:SetMaxLines(4)
    b.mark = font(b, 'body', 'gold'); b.mark:SetText('>')
    b:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    b:SetScript('OnClick', function(self, button)
        if self.done then return end
        if button == 'RightButton' then if handlers.onSkip then handlers.onSkip(self.leg) end
        elseif handlers.onArrow then handlers.onArrow(self.leg) end
    end)
    b:SetScript('OnEnter', function(self)
        if self.done then
            local stop = self.leg.stop
            UI.ShowLinesTooltip(self, { { left = stop.name, gold = true }, { left = stop.zone }, { left = 'Done.', grey = true } })
            return
        end
        if not self.current then self.hl:Show() end
        UI.ShowLinesTooltip(self, RR.Tooltip(self.leg, self.opts))
    end)
    b:SetScript('OnLeave', function(self) if not self.current then self.hl:Hide() end; UI.HideTooltip() end)
    function b:Update(v, width, opts)
        self.leg, self.current, self.opts, self.done = v.leg, v.current, opts or {}, v.done == true
        self:SetAlpha(self.done and UI.IDLE_ALPHA or 1)
        self:SetWidth(width); PaintFill(self.hl, v.current)
        self.divider:SetShown(not opts.first)
        local y, markY = 4, nil
        for i, step in ipairs(v.steps) do
            local row = self.steps[i]
            if not row then
                row = { icon = texture(self, 'flightmaster', 14, 9, 0), done = texture(self, 'stepDone', 9, 12, 0), text = font(self, 'small') }
                row.text:SetWordWrap(true); row.text:SetMaxLines(3)
                self.steps[i] = row
            end
            row.icon:ClearAllPoints(); row.icon:SetPoint('TOPLEFT', self, 'TOPLEFT', 9, -y - 2)
            row.done:ClearAllPoints(); row.done:SetPoint('TOPLEFT', self, 'TOPLEFT', 12, -y - 4)
            row.done:SetSize(9, 11)
            if not UI.Textures.Apply(row.done, 'stepDone') then row.done:SetSize(11, 11); UI.Textures.Apply(row.done, 'met') end
            row.icon:Hide(); row.done:SetShown(step.passed == true)
            if step.icon and not step.passed then
                if step.icon.atlas then
                    row.icon:SetShown(UI.Textures.Apply(row.icon, step.icon.atlas))
                else
                    local id
                    if step.icon.item then id = C_Item.GetItemIconByID(step.icon.item)
                    elseif step.icon.spell then id = _G.C_Spell.GetSpellTexture(step.icon.spell) end
                    if id then row.icon:SetTexture(id); UI.Textures.CropIcon(row.icon); row.icon:Show() end
                end
            end
            UI.Style.SetText(row.text, step.mark and 'body' or 'small')
            row.text:SetText(step.text); row.text:SetAlpha(step.passed and 0.72 or 1); line(row.text, y, 0)
            row.text:SetWidth(width - 38)
            local rowH = math.max(18, math.ceil(row.text:GetStringHeight()) + 6)
            row.text:SetHeight(rowH); row.text:Show()
            if step.mark then markY = y end
            y = y + rowH
        end
        for i = #v.steps + 1, #self.steps do local r = self.steps[i]; r.icon:Hide(); r.done:Hide(); r.text:Hide() end
        local stop = v.stop
        local icon = stop.icon or 'questActive'
        self.stopIcon:SetSize(UI.Textures.DrawDims(icon, 16)); UI.Textures.Apply(self.stopIcon, icon)
        self.stopIcon:ClearAllPoints(); self.stopIcon:SetPoint('TOPLEFT', self, 'TOPLEFT', 8, -y - 1)
        self.number:SetText(stop.number .. '. '); self.number:ClearAllPoints(); self.number:SetPoint('TOPLEFT', self, 'TOPLEFT', 30, -y)
        self.npc:SetText(stop.name); self.npc:ClearAllPoints(); self.npc:SetPoint('LEFT', self.number, 'RIGHT', 0, 0)
        self.npc:SetWidth(math.max(0, width - 38 - UI.TextWidth(self.number)))
        self.zone:SetText(stop.zone); self.zone:ClearAllPoints()
        local own = not RR.ZoneInline(UI.TextWidth(self.number) + UI.TextWidth(self.npc), UI.TextWidth(self.zone))
        if own then self.zone:SetPoint('TOPLEFT', self, 'TOPLEFT', 30, -y - 18)
        else self.zone:SetPoint('RIGHT', self, 'RIGHT', -8, 0); self.zone:SetPoint('TOP', self, 'TOP', 0, -y) end
        if stop.mark then markY = y end
        self.mark:ClearAllPoints(); self.mark:SetPoint('TOPLEFT', self, 'TOPLEFT', 1, -(markY or 0)); self.mark:SetHeight(18); self.mark:SetShown(markY ~= nil)
        y = y + 18 + (own and 14 or 0)
        for i, quest in ipairs(v.quests) do
            local q = self.quests[i] or font(self, 'small', 'gold'); self.quests[i] = q
            q:SetText(quest.title); q:SetTextColor(UI.Style.DifficultyColor(quest.level)); line(q, y, 14); q:Show(); y = y + 14
        end
        for i = #v.quests + 1, #self.quests do self.quests[i]:Hide() end
        if v.hint and v.hint ~= '' then
            self.hint:SetText(v.hint); self.hint:SetWidth(width - 38); line(self.hint, y + 2, 48)
            local h = math.min(48, self.hint:GetStringHeight()); self.hint:SetHeight(h); self.hint:Show(); y = y + 2 + h
        else self.hint:Hide() end
        self:SetHeight(y + 4)
        return y + 4
    end
    return b
end
