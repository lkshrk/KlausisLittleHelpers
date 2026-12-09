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
local depth = P.depth
local ahButton, market

local function Settings()
    return ns.GetSettings(KEY)
end

function P.AuctionHost()
    return _G.AuctionHouseFrame or _G.AuctionFrame
end

function P.SyncAHButton()
    if ahButton then ahButton:SetShown(depth.ahOpen and not P.ViewShown()) end
end

function P.HideAHButton()
    if ahButton then ahButton:Hide() end
end

local function RefreshHub()
    if ns.Hub then ns.Hub.Refresh() end
end

function P.ForgetMarket()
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
    if not (ahButton and ahButton.market) then return end
    local parts = ahButton.market
    local rep = PaintPart(parts.rep, market and market.rep)
    local favor = PaintPart(parts.favor, market and market.favor)
    parts.sep:SetShown(rep and favor)
end

function P.RefreshMarket()
    if not depth.ahOpen or P.Scanning() then return end
    local ok, result = pcall(function()
        local settings = Settings()
        return P.MarketIndex(ns.WritState.Snapshot(settings), settings)
    end)
    market = ok and result or nil
    if not ok then _G.geterrorhandler()(result) end
    P.PaintMarket()
    RefreshHub()
end

function P.MarketResult()
    return market
end

local TODAY_LABEL = { rep = "Rep writs", favor = "Favor crates" }

function P.HubToday()
    local result = P.MarketResult()
    for _, which in ipairs({ "rep", "favor" }) do
        local m = result and result[which]
        if m and m.tier == "cheap" and type(m.pct) == "number" then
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
end

function P.ShowAHButton(retried)
    if InCombatLockdown() then
        UI.Defer("KLH_WritPlannerAHButton", function() P.ShowAHButton(retried) end)
        return
    end
    local host = P.AuctionHost()
    if not host then
        if not retried then C_Timer.After(0, function() P.ShowAHButton(true) end) end
        return
    end
    if not ahButton then
        ahButton = UI.Style.Button(host, { text = "Writ Planner", width = 210, template = STRETCH,
            onClick = function() P.OpenWindow(true) end })
        ahButton:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
        local label = ahButton:GetFontString()
        label:ClearAllPoints()
        label:SetPoint("LEFT", ahButton, "LEFT", 8, 0)
        local marketArt = CreateFrame("Frame", nil, ahButton)
        marketArt:SetAllPoints(ahButton)
        local function Part(rightOf, gap)
            local part = { text = UI.Style.Text(marketArt, "body", "white"), icon = marketArt:CreateTexture(nil, "OVERLAY") }
            part.text:SetPoint("RIGHT", rightOf, rightOf == ahButton and "RIGHT" or "LEFT", -gap, 0)
            part.icon:SetSize(12, 12)
            part.icon:SetPoint("RIGHT", part.text, "LEFT", -3, 0)
            part.icon:Hide()
            return part
        end
        local favor = Part(ahButton, 8)
        local sep = marketArt:CreateTexture(nil, "ARTWORK")
        UI.PaintRule(sep)
        UI.OnLooksChanged(function() UI.PaintRule(sep) end)
        sep:SetSize(1, 14)
        sep:SetPoint("RIGHT", favor.icon, "LEFT", -7, 0)
        sep:Hide()
        ahButton.market = { favor = favor, sep = sep, rep = Part(sep, 7) }
        ahButton:HookScript("OnEnter", function(self)
            UI.ShowLinesTooltip(self, market and P.MarketLines(market) or NO_MARKET_TIP, true)
        end)
        ahButton:HookScript("OnLeave", function() UI.HideTooltip() end)
    end
    P.SyncAHButton()
    P.PaintMarket()
end

function P.WatchScan(events)
    scanWatch.scanning, scanWatch.elapsed = P.Scanning(), 0
    events:SetScript("OnUpdate", ScanTick)
end
