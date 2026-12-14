local _, ns = ...
local UI = ns.UI
local Plain = ns.Plain

local Cur = {}
ns.RouteCurrentStop = Cur

local BANNER_H, TOOL, ITEM_MIN = 20, 16, 3

local function NoWrap(fs)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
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

function Cur.Right(panel)
    local block, Cols, Items = panel.currentBlock, ns.RouteStopColumns, ns.RouteStopItems
    if not block then return end
    local quests = {}
    for _, q in ipairs(block.quests) do
        local text = q.verb .. ": " .. q.title
        quests[#quests + 1] = { text = text, long = text, icon = q.icon,
            tip = { { left = text, gold = true }, { left = q.verb .. " at " .. block.stop.name } } }
    end
    local items, ids = Items.Lines(Items.Of(block.leg.stop))
    panel.cols.itemIds = ids
    local Lay = UI.Layout
    local label = Cols.LABEL_H + Lay.ROW_GAP
    local room = Cols.Room(panel.cols:GetHeight(), label + (#items > 0 and (Lay.GROUP_GAP + label) or 0))
    local itemRoom = math.min(#items, math.max(ITEM_MIN, room - #quests), room - 1)
    local sections = { { label = "At this stop", lines = Cols.Folded("At this stop", quests, room - itemRoom, 1) } }
    if #items > 0 then sections[2] = { label = "Items", lines = Cols.Folded("Items", items, itemRoom, 1) } end
    panel.cols.right:Fill(sections)
end

function Cur.Parts(panel)
    if panel.cols then return end
    local body = panel:Body()
    panel.banner = Banner(body)
    panel.cols = ns.RouteStopColumns.Columns(body)
    panel.cols:Hide()
    panel.head = panel.cols.left.head
    panel.factPool, panel.facts = {}, {}
    ns.RouteStopItems.Watch(panel.cols, function() Cur.Right(panel) end)
    Tools(panel)
end

function Cur.Stack(panel, banner)
    local Lay = UI.Layout
    local frames = {}
    if banner then
        panel.banner.text:SetText(banner)
        frames[1] = panel.banner
    end
    panel.cols:SetHeight(panel:BodyHeight() - (banner and (BANNER_H + Lay.ROW_GAP) or 0))
    frames[#frames + 1] = panel.cols
    return frames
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
    local parts = { UI.Plural(#block.quests, "1 quest", "%d quests") }
    local time = Plain.Number(block.leg.time)
    if time and time >= 0 then parts[2] = UI.Minutes(math.max(1, math.ceil(time / 60))) end
    local zone = block.stop.zone
    if zone and zone ~= "" then return zone, table.concat(parts, UI.Style.SEP) end
    return parts[1], parts[2]
end

function Cur.Fill(panel, view)
    local block = Current(view)
    if not block then return Cur.FillStart(panel, view) end
    Cur.Parts(panel)
    local Cols, Lay = ns.RouteStopColumns, UI.Layout
    panel:SetTitle("Next stop")
    panel:SetCount("")
    panel:SetNote("")
    panel.currentLeg, panel.currentBlock, panel.guidance = block.leg, block, view.guidance
    panel:ShowTool("skip", true)
    panel:ShowTool("pin", view.guidance ~= nil and not view.paused)
    panel.facts = {}
    local frames = Cur.Stack(panel, view.paused and view.banner or nil)

    local steps, anchor = {}, nil
    for i, step in ipairs(block.steps) do
        local text = step.text
        if step.to and step.kind == "flight" then text = "Fly to " .. step.to end
        if step.to and step.kind == "boat" then text = "Sail to " .. step.to end
        local tip
        if step.from and (step.kind == "flight" or step.kind == "boat") then
            tip = { { left = text, gold = true }, { left = "From " .. step.from } }
        end
        local passed = step.passed == true
        steps[i] = { text = text, long = step.text, tip = tip, icon = StepIcon(step), grey = passed, dim = passed }
        if not anchor and not passed then anchor = i end
    end
    local tail = {}
    if block.hint then tail[1] = { text = block.hint, icon = "info" } end
    tail[#tail + 1] = { text = "Go to " .. block.stop.name, icon = "mapPin" }
    local room = Cols.Room(panel.cols:GetHeight(), Cols.HEAD_H + Lay.GROUP_GAP + Cols.LABEL_H + Lay.ROW_GAP)
    local lines = Cols.Folded("Getting there", steps, math.max(1, room - #tail), anchor or #steps + 1)
    for _, t in ipairs(tail) do lines[#lines + 1] = t end
    local main, rest = HeadLine2(block)
    panel.cols.left:Fill({ { head = { name = block.stop.name, main = main, rest = rest } }, { label = "Getting there", lines = lines } })
    Cur.Right(panel)

    local height = panel:Stack(frames)
    Cur.Retip(panel)
    return height
end

function Cur.FillStart(panel, view)
    return ns.RouteStart.Fill(panel, view)
end
