local _, ns = ...
local UI = ns.UI
local Plain = ns.Plain

local Cur = {}
ns.RouteCurrentStop = Cur

local BANNER_H, HEAD_H = 20, 58
local HEAD_ICON, HEAD_X, BAR_X, BAR_H = 20, 30, 160, 6
local TOOL = 16

local function NoWrap(fs)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

local function HeadTip(head)
    local parts = {}
    for _, fs in ipairs({ head.name, head.line2, head.line3 }) do
        if UI.IsCut(fs) then parts[#parts + 1] = fs:GetText() end
    end
    if #parts > 0 then UI.ShowTooltip(head, table.concat(parts, "\n")) else UI.HideTooltip() end
end

local function Head(parent)
    local head = CreateFrame("Frame", nil, parent)
    head:SetHeight(HEAD_H)
    head:EnableMouse(true)
    head:SetScript("OnEnter", function(self) self.hover = true; HeadTip(self) end)
    head:SetScript("OnLeave", function(self) self.hover = false; UI.HideTooltip() end)
    head:SetScript("OnHide", function(self)
        if not self.hover then return end
        self.hover = false
        UI.HideTooltip()
    end)
    head.icon = head:CreateTexture(nil, "ARTWORK")
    head.icon:SetPoint("CENTER", head, "TOPLEFT", 4 + HEAD_ICON / 2, -(4 + HEAD_ICON / 2))
    head.name = NoWrap(UI.Style.Text(head, "heading", "gold"))
    head.name:SetPoint("TOPLEFT", head, "TOPLEFT", HEAD_X, 0)
    head.note = NoWrap(UI.Style.Text(head, "small", "grey"))
    head.note:SetPoint("BOTTOMLEFT", head.name, "BOTTOMRIGHT", UI.Layout.ROW_GAP * 2, 0)
    head.line2 = NoWrap(UI.Style.Text(head, "body", "white"))
    head.line2:SetPoint("TOPLEFT", head, "TOPLEFT", HEAD_X, -24)
    head.line3 = NoWrap(UI.Style.Text(head, "small", "grey"))
    head.line3:SetPoint("TOPLEFT", head, "TOPLEFT", HEAD_X, -42)
    head.bar = UI.ProgressBar(head, { height = BAR_H })
    head.bar:SetPoint("TOPLEFT", head, "TOPLEFT", BAR_X, -46)
    head.rule = head:CreateTexture(nil, "ARTWORK")
    head.rule:SetHeight(1)
    head.rule:SetPoint("BOTTOMLEFT", head, "BOTTOMLEFT", 0, 0)
    head.rule:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", 0, 0)
    function head:OnLooksChanged() UI.PaintRule(self.rule) end
    head:OnLooksChanged()
    UI.OnLooksChanged(head)
    function head:SetRowWidth(w)
        self:SetWidth(w)
        local textW = math.max(1, w - HEAD_X)
        local noteW = self.note:IsShown() and (UI.TextWidth(self.note) + UI.Layout.ROW_GAP * 2) or 0
        self.name:SetWidth(math.max(1, math.min(UI.TextWidth(self.name), textW - noteW)))
        self.line2:SetWidth(textW)
        self.line3:SetWidth(self.bar:IsShown() and (BAR_X - HEAD_X - UI.Layout.ROW_GAP * 2) or textW)
        self.bar:SetBarWidth(math.max(1, w - BAR_X))
    end
    function head:Set(spec)
        local ok = UI.Textures.ApplyOrDot(self.icon, spec.icon, HEAD_ICON)
        self.iconName = ok and spec.icon or nil
        self.icon:Show()
        self.name:SetText(spec.name or "")
        self.note:SetText(spec.note or "")
        self.note:SetShown(spec.note ~= nil)
        self.line2:SetText(spec.line2 or "")
        self.line3:SetText(spec.line3 or "")
        self.bar:SetShown(spec.cur ~= nil)
        if spec.cur then self.bar:SetValue(spec.cur, spec.max) end
        if self:GetWidth() > 0 then self:SetRowWidth(self:GetWidth()) end
        if self.hover then HeadTip(self) end
    end
    return head
end

local function Banner(parent)
    local banner = CreateFrame("Frame", nil, parent)
    banner:SetHeight(BANNER_H)
    banner.text = NoWrap(UI.Style.Text(banner, "body", "warn"))
    banner.text:SetPoint("LEFT", banner, "LEFT", 0, 0)
    function banner:GetText() return self.text:GetText() end
    function banner:SetRowWidth(w)
        self:SetWidth(w)
        self.text:SetWidth(w)
    end
    banner:Hide()
    return banner
end

local function Leg(panel) return panel.currentLeg end

local function PinTip(panel)
    local leg, g = Leg(panel), panel.guidance
    if not leg then return end
    local verb = g and g.arrow and ("Point the " .. g.arrowName .. " arrow here") or "Set the map waypoint here"
    return { { left = verb, gold = true }, { left = "Follow the remaining route steps to " .. leg.stop.name .. ".", grey = true } }
end

local function SkipTip(panel)
    local leg = Leg(panel)
    if not leg then return end
    return { { left = "Skip this stop", gold = true }, { left = leg.stop.name, grey = true } }
end

local function Tools(panel)
    if panel.currentTools then return end
    local function Make(icon, tip, act)
        local b = UI.IconButton(panel.header, {
            icon = icon, size = TOOL, dot = true, idleAlpha = UI.IDLE_ALPHA,
            tooltip = function() return tip(panel) end,
            onClick = function()
                local leg = Leg(panel)
                if not leg then return end
                act(leg)
                if ns.RoutePage then ns.RoutePage.Update() end
            end,
        })
        b:HookScript("OnEnter", function(self) self.klhHover = true end)
        b:HookScript("OnLeave", function(self) self.klhHover = false end)
        b:HookScript("OnHide", function(self)
            if not self.klhHover then return end
            self.klhHover = false
            UI.HideTooltip()
        end)
        b.tipFn = tip
        b:Hide()
        return b
    end
    panel:AddTool("skip", Make("skip", SkipTip, function(leg) ns.RoutePlanner.SkipLeg(leg) end))
    panel:AddTool("pin", Make("mapPin", PinTip, function(leg) ns.RoutePlanner.PointAt(leg) end))
    panel.currentTools = true
end

function Cur.Retip(panel)
    for _, t in ipairs(panel.tools) do
        local b = t.button
        if b.klhHover and b.tipFn then
            if t.hidden then
                b.klhHover = false
                UI.HideTooltip()
            else
                local lines = b.tipFn(panel)
                if lines then UI.ShowLinesTooltip(b, lines) end
            end
        end
    end
end

function Cur.Parts(panel)
    if panel.head then return end
    local body = panel:Body()
    panel.banner = Banner(body)
    panel.head = Head(body)
    panel.head:Hide()
    panel.cols = ns.RouteStopColumns.Columns(body)
    panel.cols:Hide()
    panel.items = ns.RouteStopItems.Frame(body)
    panel.factPool, panel.facts = {}, {}
    Tools(panel)
end

local function Current(view)
    for _, block in ipairs(view.blocks or {}) do
        if block.current then return block end
    end
    return view.blocks and view.blocks[1]
end

local function StepIcon(step)
    if step.passed then return "done" end
    local icon = step.icon
    if not icon then return nil end
    if icon.atlas then return icon.atlas end
    if icon.item then
        local api = _G.C_Item
        return api and api.GetItemIconByID and Plain.Number(api.GetItemIconByID(icon.item))
    end
    if icon.spell then
        local api = _G.C_Spell
        return api and api.GetSpellTexture and Plain.Number(api.GetSpellTexture(icon.spell))
    end
end

local function HeadLine2(block)
    local leg = block.leg
    local parts = {}
    if block.stop.zone then parts[#parts + 1] = block.stop.zone end
    parts[#parts + 1] = UI.Plural(#block.quests, "1 quest", "%d quests")
    local time = Plain.Number(leg.time)
    if time and time >= 0 then parts[#parts + 1] = UI.Minutes(math.max(1, math.ceil(time / 60))) end
    return table.concat(parts, UI.Style.SEP)
end

function Cur.Fill(panel, view, progress)
    local block = Current(view)
    if not block then return Cur.FillStart(panel, view) end
    Cur.Parts(panel)
    panel:SetTitle("Next stop")
    panel:SetCount("")
    panel:SetNote("")
    panel.currentLeg, panel.guidance = block.leg, view.guidance
    panel:ShowTool("skip", true)
    panel:ShowTool("pin", view.guidance ~= nil and not view.paused)

    local p = progress or {}
    panel.head:Set({
        icon = block.stop.icon, name = block.stop.name, line2 = HeadLine2(block),
        line3 = p.total and (p.done .. " of " .. p.total .. " stops done") or nil,
        cur = p.total and p.done, max = p.total,
    })

    local steps, anchor = {}, nil
    for i, step in ipairs(block.steps) do
        local text = step.text
        if step.to and step.kind == "flight" then text = "Fly to " .. step.to end
        if step.to and step.kind == "boat" then text = "Sail to " .. step.to end
        local tip
        if step.from and (step.kind == "flight" or step.kind == "boat") then
            tip = { { left = text, gold = true }, { left = "From " .. step.from } }
        end
        steps[i] = { text = text, long = step.text, tip = tip, icon = StepIcon(step), grey = step.passed == true }
        if not anchor and step.passed ~= true then anchor = i end
    end
    local tail = {}
    if block.hint then tail[1] = { text = block.hint, icon = "info" } end
    tail[#tail + 1] = { text = "Go to " .. block.stop.name, icon = "mapPin" }
    panel.cols.left:Fill("Getting there", steps, anchor or #steps + 1, tail)
    local quests = {}
    for _, q in ipairs(block.quests) do
        quests[#quests + 1] = { text = q.title, icon = q.icon, long = q.verb .. ": " .. q.title,
            tip = { { left = q.title, gold = true }, { left = q.verb .. " at " .. block.stop.name } } }
    end
    panel.cols.right:Fill("At this stop", quests, 1)

    panel.items:SetItems(ns.RouteStopItems.Of(block.leg.stop))

    panel.facts = {}
    local frames = {}
    if view.paused then
        panel.banner.text:SetText(view.banner)
        frames[1] = panel.banner
    end
    frames[#frames + 1] = panel.head
    frames[#frames + 1] = panel.cols
    frames[#frames + 1] = panel.items
    local height = panel:Stack(frames)
    Cur.Retip(panel)
    return height
end

function Cur.FillStart(panel, view)
    return ns.RouteStart.Fill(panel, view)
end
