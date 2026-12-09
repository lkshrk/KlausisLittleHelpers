local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function AuctionHouse(fx)
    local host = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
    host:SetSize(800, 600)
    _G.AuctionHouseFrame = host
    return host
end

local function AHButton(fx)
    for _, f in ipairs(fx.env.frames) do
        if f.kind == "Button" and f.text == "Writ Planner" then return f end
    end
end

local function Ticks(fx) fx.env.RunTimers() end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false })
    local P, env = fx.P, fx.env
    AuctionHouse(fx)
    fx.Enable()
    eq(fx.spec.hub.section, nil, "no rail section")
    ok(P.Window(), "independent planner window")

    fx.Open("other")
    eq(fx.ns.Hub.Current(), "other", "the hub shows another page")
    env.FireEvent("AUCTION_HOUSE_SHOW")
    Ticks(fx)
    local button = AHButton(fx)
    ok(button ~= nil, "the AH shows the Writ Planner button")
    eq(button.shown, true, "visible while the hub is on another page")
    eq(button:GetWidth(), 210)
    P.ForgetMarket()
    env.Fire(button, "OnEnter")
    eq(env.tooltip.lines[1].left, "Open the planner", "without a market result the tooltip is a gold verb")
    local function Is(line, name)
        local r, g, b = fx.ns.UI.Style.Color(name)
        return line.r == r and line.g == g and line.b == b
    end
    ok(Is(env.tooltip.lines[1], "gold"), "the verb is gold")
    ok(not Is(env.tooltip.lines[2], "gold") and Is(env.tooltip.lines[2], "grey"), "the detail is grey, not gold")
    eq(env.tooltip.lines[2].left, "The cheapest writs and crates for a reputation or Favor target.", "and a grey detail line")
    eq(#env.tooltip.lines, 2)
    env.Fire(button, "OnLeave")
    P.RefreshMarket()
    ok(P.MarketResult() ~= nil, "the market result is back")
    env.Fire(button, "OnEnter")
    eq(env.tooltip.lines[1].left, "Writ & Crate Planner", "with a market result the tooltip is the market lines")
    ok(#env.tooltip.lines > 2)
    env.Fire(button, "OnLeave")
    env.Fire(button, "OnClick")
    Ticks(fx)
    eq(P.ViewShown(), true, "the button opens the planner")
    eq(button.shown, false, "and hides while the page shows")

    fx.Type("600")
    fx.Search()
    fx.Complete()
    local completed = P.LastResult()
    ok(completed ~= nil, "a search at the AH completes")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    Ticks(fx)
    eq(fx.ns.Hub.IsShown(), true, "closing the AH with the hub on Writs leaves the hub open")
    eq(P.ViewShown(), false, "attached planner closes with AH")
    eq(button.shown, false, "the button hides with the AH")
    eq(P.LastResult(), completed, "the completed result stays")
    local text = fx.win.side.summary:GetText()
    ok(text:find("Calculated:", 1, true), "the summary says when it was calculated: " .. text)
    ok(text:find("Prices may have changed", 1, true), "and that prices may have changed: " .. text)

    fx.Open("other")
    env.FireEvent("AUCTION_HOUSE_SHOW")
    Ticks(fx)
    eq(button.shown, true, "an AH opened with the hub elsewhere shows the button")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    Ticks(fx)
    eq(fx.ns.Hub.Current(), "other", "closing the AH with the hub on another page never changes the page")
    eq(fx.ns.Hub.IsShown(), true)
    eq(button.shown, false, "the button hides with the AH")

    env.FireEvent("AUCTION_HOUSE_SHOW")
    Ticks(fx)
    eq(button.shown, true)
    P.ToggleWindow()
    eq(button.shown, false, "toggling the hub onto Writs hides the button")
    P.ToggleWindow()
    eq(P.ViewShown(), false, "the planner closes")
    eq(button.shown, true, "and the button returns while the AH is open")
    P.ToggleWindow()
    eq(button.shown, false)
    fx.win.IsVisible = function() return true end
    P.ToggleWindow()
    eq(button.shown, true, "the button returns whatever the page reports for its own visibility while hiding")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    local host = AuctionHouse(fx)
    local left, right = 100, 900
    host.GetLeft = function() return left end
    host.GetRight = function() return right end
    fx.Enable()
    local P = fx.P
    local stop, stops = P.StopAll, 0
    P.StopAll = function(...) stops = stops + 1; return stop(...) end
    P.OpenWindow(true)
    local window = P.Window()
    local point, rel, relPoint = window:GetPoint()
    eq(point, "TOPLEFT", "sidecar prefers right when it fits")
    eq(rel, host); eq(relPoint, "TOPRIGHT")
    window:Hide()
    eq(stops, 1, "one lifecycle stop per hide")
    left, right = 1000, 1800
    P.OpenWindow(true)
    point, rel, relPoint = window:GetPoint()
    eq(point, "TOPRIGHT", "sidecar moves left when the right does not fit")
    eq(rel, host); eq(relPoint, "TOPLEFT")
    window:Hide()
    eq(stops, 2, "reopening arms exactly one more stop")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    fx.Enable()
    fx.slash("")
    eq(fx.P.ViewShown(), true, "/klh writs opens planner")
    fx.slash("")
    eq(fx.P.ViewShown(), false, "and a second one closes it")
    fx.spec.launcher.onClick()
    eq(fx.P.ViewShown(), true, "launcher opens planner")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, usable = false, noOpen = true })
    fx.Enable()
    local printedBefore = #fx.printed
    fx.slash("")
    eq(fx.ns.Hub.IsShown(), false, "an unusable API opens nothing from the slash")
    ok(#fx.printed > printedBefore, "and says why")
    eq(fx.printed[#fx.printed], select(2, fx.P.Usable()), "with the planner's own text")
    fx.Open("writs")
    eq(fx.win.empty:IsShown(), true, "the page shows its empty state")
    eq(fx.win.body:IsShown(), false)
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true })
    fx.Enable()
    _G.Auctionator = nil
    local why = select(2, fx.P.Usable())
    local before = #fx.printed
    fx.spec.launcher.onClick()
    eq(fx.printed[#fx.printed], why, "the launcher prints the planner's reason")
    fx.slash("")
    eq(#fx.printed, before + 2)
    eq(fx.printed[#fx.printed], why, "and the slash prints the same reason, read at call time")
    eq(fx.ns.Hub.IsShown(), false)
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, noOpen = true, ahOpen = false })
    local host = AuctionHouse(fx)
    host.GetLeft = function() return 600 end
    host.GetRight = function() return 1500 end
    fx.Enable()
    local P, env, UI = fx.P, fx.env, fx.ns.UI
    env.FireEvent("AUCTION_HOUSE_SHOW")
    Ticks(fx)
    P.OpenWindow(true)
    eq(P.Window():GetPoint(), "TOPRIGHT", "neither side fits: use the larger left gap")
    local target = fx.win.controls.target
    UI.DropdownMenu(target, { { text = "Standing" } })
    eq(UI.IsMenuOpen(target), true)
    P.Window():Hide()
    eq(UI.IsMenuOpen(target), false, "closing the planner closes its standings menu")
    P.OpenWindow(true)
    local other = CreateFrame("Button", nil, UIParent)
    UI.DropdownMenu(other, { { text = "Other" } })
    P.Window():Hide()
    eq(UI.IsMenuOpen(other), true, "closing the planner leaves another menu alone")
    UI.CloseMenus()
    env.combat = true
    P.OpenWindow(true)
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.combat = false
    env.FireEvent("PLAYER_REGEN_ENABLED")
    Ticks(fx)
    eq(P.ViewShown(), false, "an attached open from a previous AH visit is cancelled")
    env.combat = true
    P.OpenWindow(false)
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.combat = false
    env.FireEvent("PLAYER_REGEN_ENABLED")
    Ticks(fx)
    eq(P.ViewShown(), true, "a deferred standalone open survives AH closure")
    fx.Done()
end
