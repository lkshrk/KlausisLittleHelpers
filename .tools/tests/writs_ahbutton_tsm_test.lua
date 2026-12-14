local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Tsm(state)
    return {
        GetCustomPriceValue = function() return 20000 end,
        IsCustomPriceValid = function() return true end,
        IsUIVisible = function(name)
            state.asked = name
            if state.throw then error("boom") end
            return state.front
        end,
    }
end

local function AuctionHouse()
    local host = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
    host:SetSize(800, 600)
    _G.AuctionHouseFrame = host
    return host
end

local function Buttons(fx)
    local attached, float
    for _, f in ipairs(fx.env.frames) do
        if f.kind == "Button" and f.text == "Writ Planner" then
            if f.strata == "HIGH" then float = f else attached = f end
        end
    end
    return attached, float
end

local function Start(opts)
    local state = { front = false }
    local fx = Build({ atlases = "all", feature = true, ahOpen = false, noOpen = true, tsm = Tsm(state),
        auctionator = opts and opts.auctionator })
    AuctionHouse()
    fx.Enable()
    return fx, state
end

do
    local fx, state = Start()
    local P, env = fx.P, fx.env
    eq(P.TsmFront(), false, "AH closed: TradeSkillMaster's window is not in front")
    eq(state.asked, nil, "and TSM is not asked while the AH is closed")
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    local attached, float = Buttons(fx)
    eq(state.asked, "AUCTION")
    eq(attached.shown, true, "default window: the attached button shows")
    eq(float, nil, "and no free button is made")

    state.front = true
    P.AHTick(nil, 0.2)
    eq(attached.shown, true, "the poll waits half a second")
    P.AHTick(nil, 0.3)
    attached, float = Buttons(fx)
    ok(float ~= nil, "TSM's window in front: the free button is made")
    eq(float.shown, true)
    eq(attached.shown, false, "and the attached one hides")
    eq(float:GetWidth(), 210)
    eq(float.movable, true); eq(float.clamped, true)
    local point, rel, relPoint, x, y = float:GetPoint(1)
    eq(point, "TOP"); eq(rel, UIParent); eq(relPoint, "TOP"); eq(x, 0); eq(y, -120)

    P.ForgetMarket()
    env.Fire(float, "OnEnter")
    eq(env.tooltip.lines[1].left, "Open the planner")
    eq(env.tooltip.lines[#env.tooltip.lines].left, "Drag: move", "the free button says it can be moved")
    env.Fire(float, "OnLeave")
    env.Fire(attached, "OnEnter")
    eq(#env.tooltip.lines, 2, "the attached button's tooltip is unchanged")
    env.Fire(attached, "OnLeave")

    env.Fire(float, "OnDragStart")
    eq(float.moving, true)
    float:ClearAllPoints()
    float:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
    env.Fire(float, "OnDragStop")
    eq(float.moving, false)
    eq(table.concat(fx.settings.ahButtonPoint, ","), "TOPLEFT,TOPLEFT,40,-60", "the drag saves the position")

    state.front = false
    P.AHTick(nil, 0.5)
    eq(float.shown, false, "switched to the default window: the free button hides")
    eq(attached.shown, true, "and the attached one is back")

    state.front = true
    P.AHTick(nil, 0.5)
    eq(float.shown, true)
    eq((select(4, float:GetPoint(1))), 40, "the saved position is kept")
    env.Fire(float, "OnClick")
    env.RunTimers()
    eq(P.ViewShown(), true, "the free button opens the planner")
    eq(float.shown, false, "and hides while the planner shows")
    eq(attached.shown, false)
    eq((P.Window():GetPoint(1)), "CENTER", "the planner is not attached to the off-screen default window")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.RunTimers()
    eq(P.ViewShown(), true, "a planner opened on its own stays when the AH closes")
    P.Window():Hide()
    eq(float.shown, false, "AH closed: no button")
    eq(attached.shown, false)

    fx.settings.ahButtonPoint = nil
    fx.spec.onReset()
    eq((select(5, float:GetPoint(1))), -120, "a profile reset puts the free button back at its default place")
    fx.Done()
end

do
    local fx, state = Start()
    local P, env = fx.P, fx.env
    state.front = true
    env.combat = true
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    P.AHTick(nil, 0.5)
    local attached, float = Buttons(fx)
    eq(attached, nil, "in combat no button is made")
    eq(float, nil)
    env.combat = false
    env.FireEvent("PLAYER_REGEN_ENABLED")
    env.RunTimers()
    attached, float = Buttons(fx)
    ok(float and float.shown, "after combat the free button shows")
    eq(attached.shown, false)
    env.combat = true
    state.front = false
    P.AHTick(nil, 0.5)
    eq(float.shown, false, "switching in combat still swaps the made buttons")
    eq(attached.shown, true)
    env.combat = false

    state.front, state.throw = true, true
    P.AHTick(nil, 0.5)
    eq(float.shown, false, "a failing TSM call counts as the default window")
    eq(attached.shown, true)
    fx.Done()
end

do
    local fx, state = Start()
    local P, env = fx.P, fx.env
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    state.front = true
    fx.Open("writs")
    fx.Search("600")
    fx.Complete()
    fx.Pick(1)
    local clicked = 0
    _G.AuctionatorTabs_Shopping = { Click = function() clicked = clicked + 1 end }
    P.CreateList(true)
    eq(clicked, 0, "with TSM's window in front the Auctionator tab is not clicked")
    ok(fx.printed[#fx.printed]:find("Switch to the default auction house window", 1, true), fx.printed[#fx.printed])
    state.front = false
    P.CreateList(true)
    eq(clicked, 1, "with the default window the list opens as before")
    _G.AuctionatorTabs_Shopping = nil
    fx.Done()
end

local function TsmWindow(opts)
    opts = opts or {}
    local f = CreateFrame("Frame", opts.name, UIParent)
    f:SetSize(opts.w or 1000, opts.h or 700)
    f:EnableMouse(true); f:SetMovable(true); f:SetToplevel(true); f:SetFrameStrata("HIGH"); f:SetFrameLevel(3)
    f.box = { left = 100, right = 1100, top = 800, bottom = 100 }
    f.forbidden = opts.forbidden or false
    function f:IsForbidden()
        if opts.throw then error("forbidden") end
        return self.forbidden
    end
    function f:IsProtected() return opts.protected or false end
    function f:IsMouseEnabled() return self.mouse == true end
    function f:IsMovable() return self.movable == true end
    function f:IsToplevel() return self.toplevel == true end
    function f:GetEffectiveScale() return self.eff or 1 end
    function f:GetLeft() return self.box.left end
    function f:GetRight() return self.box.right end
    function f:GetTop() return self.box.top end
    function f:GetBottom() return self.box.bottom end
    if opts.registered ~= false then _G[tostring(f)] = f end
    return f
end

local function Point(f)
    local point, rel, relPoint, x, y = f:GetPoint(1)
    return point, rel, relPoint, x, y
end

local function Front(opts)
    local fx, state = Start()
    UIParent:SetSize(1920, 1080)
    local win = TsmWindow(opts)
    fx.env.FireEvent("AUCTION_HOUSE_SHOW")
    fx.env.RunTimers()
    state.front = true
    fx.P.AHTick(nil, 0.5)
    return fx, state, win
end

do
    local fx, state, win = Front()
    local P, env = fx.P, fx.env
    TsmWindow({ w = 3000, h = 2000, registered = false })
    TsmWindow({ w = 3000, h = 2000, name = "SomeNamedWindow" })
    TsmWindow({ w = 3000, h = 2000, forbidden = true })
    TsmWindow({ w = 3000, h = 2000, protected = true })
    TsmWindow({ w = 3000, h = 2000, throw = true })
    TsmWindow({ w = 700, h = 400 })
    local idle = TsmWindow({ w = 3000, h = 2000 })
    idle:EnableMouse(false)
    local hidden = TsmWindow({ w = 3000, h = 2000 })
    hidden:Hide()
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), win, "TSM's window is found among UIParent's children")
    local attached, float = Buttons(fx)
    eq(float.shown, true); eq(attached.shown, false)
    local point, rel, relPoint, x, y = Point(float)
    eq(point, "BOTTOMRIGHT"); eq(rel, win); eq(relPoint, "TOPRIGHT"); eq(x, 0); eq(y, 4)
    eq(float.parent, UIParent, "the button stays a child of UIParent")
    eq(float:GetFrameStrata(), "HIGH"); eq(float:GetFrameLevel(), 13, "above TSM's window")
    eq(win.parent, UIParent, "TSM's window is not reparented")
    eq(win.scripts and next(win.scripts), nil, "and gets no script")

    P.ForgetMarket()
    env.Fire(float, "OnEnter")
    ok(env.tooltip.lines[#env.tooltip.lines].left ~= "Drag: move", "a docked button does not offer dragging")
    env.Fire(float, "OnLeave")
    env.Fire(float, "OnDragStart")
    ok(not float.moving, "and does not move")
    env.Fire(float, "OnDragStop")
    eq(fx.settings.ahButtonPoint, nil, "nor save a position")
    fx.settings.ahButtonPoint = { "TOPLEFT", "TOPLEFT", 40, -60 }
    fx.spec.onReset()
    eq((Point(float)), "BOTTOMRIGHT", "a profile reset leaves the docked button docked")

    win.box.top = 1070
    P.AHTick(nil, 0.5)
    point, rel, relPoint, x, y = Point(float)
    eq(point, "TOPRIGHT", "no room above: the button goes below the window")
    eq(rel, win); eq(relPoint, "BOTTOMRIGHT"); eq(x, 0); eq(y, -4)
    win.box.top = 800
    P.AHTick(nil, 0.5)
    eq((Point(float)), "BOTTOMRIGHT")

    local larger = TsmWindow({ w = 1400, h = 900 })
    P.AHTick(nil, 0.5)
    eq(select(2, Point(float)), win, "a found window is kept while it still matches")
    win:Hide()
    P.AHTick(nil, 0.5)
    eq(select(2, Point(float)), larger, "once it stops matching the largest match is taken")
    larger.forbidden = true
    P.AHTick(nil, 0.5)
    point, rel, relPoint, x, y = Point(float)
    eq(point, "TOPLEFT", "no match: the free button at its saved place")
    eq(rel, UIParent); eq(relPoint, "TOPLEFT"); eq(x, 40); eq(y, -60)
    eq(float.shown, true)
    env.Fire(float, "OnEnter")
    eq(env.tooltip.lines[#env.tooltip.lines].left, "Drag: move")
    env.Fire(float, "OnLeave")
    env.Fire(float, "OnDragStart")
    eq(float.moving, true, "and it can be dragged again")
    win:Show()
    P.AHTick(nil, 0.5)
    eq(float.moving, false, "docking ends a drag")
    eq(select(2, Point(float)), win)

    state.front = false
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), nil, "the default window in front: no TSM frame is held")
    eq(float.shown, false); eq(attached.shown, true)
    state.front = true
    P.AHTick(nil, 0.5)
    eq(float.shown, true)
    eq(select(2, Point(float)), win, "and back")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.RunTimers()
    eq(float.shown, false)
    eq(P.TsmFrame(), nil)
    fx.Done()
end

do
    local fx, state, win = Front()
    local P, env = fx.P, fx.env
    local host = _G.AuctionHouseFrame
    win.box.left, win.box.right = 100, 1100
    P.OpenWindow(true)
    env.RunTimers()
    local window = P.Window()
    local point, rel, relPoint, x, y = Point(window)
    eq(point, "TOPLEFT", "the planner opens right of TSM's window")
    eq(rel, win); eq(relPoint, "TOPRIGHT"); eq(x, 4); eq(y, 0)
    eq(window:GetFrameStrata(), "HIGH", "in TSM's strata")
    eq(window.parent, UIParent)

    state.front = false
    P.AHTick(nil, 0.5)
    point, rel = Point(window)
    eq(point, "TOPLEFT"); eq(rel, host, "WoW UI: the planner moves to the default window")
    eq(window:GetFrameStrata(), "MEDIUM")
    state.front = true
    P.AHTick(nil, 0.5)
    eq(select(2, Point(window)), win, "and back to TSM's")
    eq(window:GetFrameStrata(), "HIGH")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.RunTimers()
    eq(window.shown, false, "an attached planner closes with the auction house")
    eq(window:GetFrameStrata(), "MEDIUM")

    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    win.box.left, win.box.right = 900, 1900
    P.AHTick(nil, 0.5)
    P.OpenWindow(true)
    point, rel, relPoint, x = Point(window)
    eq(point, "TOPRIGHT", "no room on the right: left of TSM's window")
    eq(rel, win); eq(relPoint, "TOPLEFT"); eq(x, -4)
    window:Hide()

    win.box.left, win.box.right = 60, 1860
    P.OpenWindow(true)
    point, rel, relPoint, x, y = Point(window)
    eq(point, "TOPRIGHT", "no room beside it: the planner lies over the window's right edge")
    eq(rel, win); eq(relPoint, "TOPRIGHT"); eq(x, -8); eq(y, -40)
    eq(window:GetFrameStrata(), "DIALOG", "one strata above TSM's window")
    env.FireEvent("AUCTION_HOUSE_CLOSED")
    env.RunTimers()
    eq(window.shown, false, "and closes with the auction house")
    eq(window:GetFrameStrata(), "MEDIUM")
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    P.AHTick(nil, 0.5)
    win.box.top, win.box.bottom = 500, 20
    P.OpenWindow(true)
    eq((Point(window)), "CENTER", "that would leave the screen: the planner opens at its saved place")
    eq(window:GetFrameStrata(), "HIGH", "in TSM's strata")
    win.box.top, win.box.bottom = 800, 100
    win:Hide()
    P.AHTick(nil, 0.5)
    eq((Point(window)), "CENTER", "TSM's window lost: still unattached")
    win:Show()
    win.box.left, win.box.right = 100, 1100
    P.AHTick(nil, 0.5)
    eq(select(2, Point(window)), win, "found again with room: attached")
    env.combat = true
    state.front = false
    P.AHTick(nil, 0.5)
    eq(select(2, Point(window)), win, "in combat the planner is not moved")
    env.combat = false
    P.AHTick(nil, 0.5)
    eq(select(2, Point(window)), host)
    window:Hide()
    fx.Done()
end

do
    local fx, state = Start()
    local P, env = fx.P, fx.env
    UIParent:SetSize(1920, 1080)
    local main = TsmWindow({ w = 1600, h = 900 })
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    eq(P.TsmFrame(), nil)
    local auction = TsmWindow({ w = 900, h = 600 })
    state.front = true
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), auction, "a window shown before TSM's auction UI was in front is not the auction window")
    local _, float = Buttons(fx)
    eq(select(2, Point(float)), auction)
    auction:Hide()
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), main, "with no other match the largest window is taken")
    auction:Show()
    state.front = false
    P.AHTick(nil, 0.5)
    auction:Hide()
    main:Hide()
    state.front = true
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), nil)
    main:Show()
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), main, "a window hidden meanwhile counts as new again")
    fx.Done()
end

do
    local fx, state = Start()
    local P, env = fx.P, fx.env
    UIParent:SetSize(1920, 1080)
    local auction = TsmWindow({ w = 900, h = 600 })
    local main = TsmWindow({ w = 1600, h = 900 })
    state.front = true
    env.FireEvent("AUCTION_HOUSE_SHOW")
    env.RunTimers()
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), main, "both already shown at the first look: the largest is taken")
    auction:Hide()
    state.front = false
    P.AHTick(nil, 0.5)
    auction:Show()
    state.front = true
    P.AHTick(nil, 0.5)
    eq(P.TsmFrame(), auction, "after one switch to the default window the auction window is known")
    fx.Done()
end
