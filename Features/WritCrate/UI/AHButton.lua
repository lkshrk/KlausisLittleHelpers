local _, ns = ...

ns.WritPlanner = ns.WritPlanner or {}
local P = ns.WritPlanner
local UI = ns.UI

local KEY = "WritCratePlanner"
local STRETCH = "UIMenuButtonStretchTemplate"
local NO_MARKET_TIP = {
    { left = "Open the planner", gold = true },
    { left = "The cheapest writs and crates for a reputation or Favor target.", grey = true },
}
local FLOAT_POINT = { "TOP", "TOP", 0, -120 }
local FLOAT_DEFER = "KLH_WritPlannerFloatButton"
local DOCK_GAP = 4
local depth = P.depth
local ahButton, floatButton, market
local dock = setmetatable({}, { __mode = "v" })
local dragging = false

local function Settings()
    return ns.GetSettings(KEY)
end

function P.PlaceAHButton()
    if not floatButton or dock.frame then return end
    local p = Settings().ahButtonPoint
    if type(p) ~= "table" then p = FLOAT_POINT end
    floatButton:ClearAllPoints()
    floatButton:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

function P.HideAHButton()
    if ahButton then ahButton:Hide() end
    if floatButton then floatButton:Hide() end
end

local function RefreshHub()
    if ns.Hub then ns.Hub.Refresh() end
end

local MARKET = "KLH_WritMarket"
P.MARKET_KEY = MARKET

function P.ForgetMarket()
    ns.Async.Cancel(MARKET)
    market = nil
    RefreshHub()
end

local function PaintPart(part, m)
    local text, tier = P.MarketPart(m)
    part.text:SetText(text or "")
    local name = tier and ns.WritHistory.TIER_ICON[tier]
    if name and UI.Textures.Apply(part.icon, name) then
        local c = ns.WritHistory.TIER_COLOR[tier]
        part.icon:SetVertexColor(c[1], c[2], c[3])
        part.icon:Show()
    else
        part.icon:Hide()
    end
    return text ~= nil
end

function P.PaintMarket()
    for _, button in ipairs({ ahButton or false, floatButton or false }) do
        if button then
            local parts = button.market
            local rep = PaintPart(parts.rep, market and market.rep)
            local favor = PaintPart(parts.favor, market and market.favor)
            parts.sep:SetShown(rep and favor)
        end
    end
end

function P.RefreshMarket()
    if not depth.ahOpen or P.Scanning() then return end
    ns.Async.Cancel(MARKET)
    ns.Async.Run(MARKET, function()
        local settings = Settings()
        return P.MarketIndex(ns.WritState.Snapshot(settings), settings)
    end, function(good, result)
        market = good and result or nil
        P.PaintMarket()
        RefreshHub()
    end)
end

function P.MarketResult()
    return market
end

local TODAY_LABEL = { rep = "Rep writs", favor = "Favor crates" }

function P.WritsLeft()
    local quest = _G.C_QuestLog
    if not (quest and quest.IsQuestFlaggedCompleted) then return true end
    local group = _G.UnitFactionGroup and _G.UnitFactionGroup("player")
    local faction = group == "Alliance" and "A" or group == "Horde" and "H" or nil
    for _, row in ipairs(ns.Data.Writs or {}) do
        if (not row.friendly or not faction or row.friendly:find(faction, 1, true))
            and ns.Plain.Flag(quest.IsQuestFlaggedCompleted(row.questID)) ~= true then
            return true
        end
    end
    return false
end

function P.HubToday()
    local result = P.MarketResult()
    for _, which in ipairs({ "rep", "favor" }) do
        local m = result and result[which]
        if m and m.tier == "cheap" and type(m.pct) == "number" and (which ~= "rep" or P.WritsLeft()) then
            local percent = math.floor(-m.pct * 100 + 0.5)
            return { {
                text = "Writ market", detail = TODAY_LABEL[which] .. " " .. percent .. "% below usual",
                value = "-" .. percent .. "%", valueColor = "green", icon = "hubWrits",
                action = { icon = "pageNext", verb = "Open planner", detail = "Compare writ and crate costs.",
                    run = function() P.OpenWindow(true) end },
            } }
        end
    end
end

local scanWatch = { scanning = false, elapsed = 0 }

local function ScanTick(_, elapsed)
    scanWatch.elapsed = scanWatch.elapsed + (elapsed or 0)
    if scanWatch.elapsed < 0.5 then return end
    scanWatch.elapsed = 0
    local now = P.Scanning()
    if scanWatch.scanning and not now then P.RefreshMarket() end
    scanWatch.scanning = now
    P.SyncAHButton()
end
P.AHTick = ScanTick

local function Build(parent, extra)
    local button = UI.Style.Button(parent, { text = "Writ Planner", width = 210, template = STRETCH,
        onClick = function() P.OpenWindow(true) end })
    local label = button:GetFontString()
    label:ClearAllPoints()
    label:SetPoint("LEFT", button, "LEFT", 8, 0)
    local marketArt = CreateFrame("Frame", nil, button)
    marketArt:SetAllPoints(button)
    local function Part(rightOf, gap)
        local part = { text = UI.Style.Text(marketArt, "body", "white"), icon = marketArt:CreateTexture(nil, "OVERLAY") }
        part.text:SetPoint("RIGHT", rightOf, rightOf == button and "RIGHT" or "LEFT", -gap, 0)
        part.icon:SetSize(12, 12)
        part.icon:SetPoint("RIGHT", part.text, "LEFT", -3, 0)
        part.icon:Hide()
        return part
    end
    local favor = Part(button, 8)
    local sep = marketArt:CreateTexture(nil, "ARTWORK")
    UI.PaintRule(sep)
    UI.OnLooksChanged(function() UI.PaintRule(sep) end)
    sep:SetSize(1, 14)
    sep:SetPoint("RIGHT", favor.icon, "LEFT", -7, 0)
    sep:Hide()
    button.market = { favor = favor, sep = sep, rep = Part(sep, 7) }
    button:HookScript("OnEnter", function(self)
        local lines = market and P.MarketLines(market) or { NO_MARKET_TIP[1], NO_MARKET_TIP[2] }
        local extraLine = extra and extra()
        if extraLine then lines[#lines + 1] = { left = extraLine, grey = true } end
        UI.ShowLinesTooltip(self, lines, true)
    end)
    button:HookScript("OnLeave", function() UI.HideTooltip() end)
    return button
end

local function FloatButton()
    local button = Build(UIParent, function() return not dock.frame and "Drag: move" or nil end)
    button:SetFrameStrata("HIGH")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self)
        if dock.frame then return end
        dragging = true
        self:StartMoving()
    end)
    button:SetScript("OnDragStop", function(self)
        if not dragging then return end
        dragging = false
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint(1)
        Settings().ahButtonPoint = { point, relPoint, x, y }
    end)
    button:Hide()
    return button
end

local function Dock(target)
    local side = "above"
    local box = P.ScreenBox(target)
    local room = floatButton:GetHeight() + DOCK_GAP
    if box.top and box.bottom and box.top + room > UIParent:GetHeight() and box.bottom - room >= 0 then
        side = "below"
    end
    if dock.frame == target and dock.side == side then return end
    if dragging then
        dragging = false
        floatButton:StopMovingOrSizing()
    end
    dock.frame, dock.side = target, side
    floatButton:ClearAllPoints()
    if side == "above" then
        floatButton:SetPoint("BOTTOMRIGHT", target, "TOPRIGHT", 0, DOCK_GAP)
    else
        floatButton:SetPoint("TOPRIGHT", target, "BOTTOMRIGHT", 0, -DOCK_GAP)
    end
    local strata, level = P.FrameRead(target, "GetFrameStrata"), P.FrameRead(target, "GetFrameLevel")
    floatButton:SetFrameStrata(type(strata) == "string" and strata or "HIGH")
    floatButton:SetFrameLevel((type(level) == "number" and level or 0) + 10)
end

local function Undock()
    if not dock.side then return end
    dock.frame, dock.side = nil, nil
    floatButton:SetFrameStrata("HIGH")
    P.PlaceAHButton()
end

function P.SyncAHButton()
    local target = P.TsmFrame()
    local want = depth.ahOpen and not P.ViewShown()
    local tsm = want and P.TsmFront()
    if ahButton then ahButton:SetShown(want and not tsm) end
    if tsm and not floatButton then
        if InCombatLockdown() then
            UI.Defer(FLOAT_DEFER, P.SyncAHButton)
            return
        end
        floatButton = FloatButton()
        P.PlaceAHButton()
        P.PaintMarket()
    end
    if floatButton then
        if tsm then
            if target then Dock(target) else Undock() end
        end
        floatButton:SetShown(tsm and true or false)
    end
    if P.SyncWindow then P.SyncWindow() end
end

function P.ShowAHButton(retried)
    if InCombatLockdown() then
        UI.Defer("KLH_WritPlannerAHButton", function() P.ShowAHButton(retried) end)
        return
    end
    local host = P.AuctionHost()
    if not host then
        if not retried then C_Timer.After(0, function() P.ShowAHButton(true) end) end
        P.SyncAHButton()
        return
    end
    if not ahButton then
        ahButton = Build(host)
        ahButton:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
    end
    P.SyncAHButton()
    P.PaintMarket()
end

function P.WatchScan(events)
    scanWatch.scanning, scanWatch.elapsed = P.Scanning(), 0
    events:SetScript("OnUpdate", ScanTick)
end
