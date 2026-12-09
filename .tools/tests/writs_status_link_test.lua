local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Tip(fx, frame)
    fx.env.tooltip.lines = {}
    fx.env.Fire(frame, "OnEnter")
    local out = {}
    for _, l in ipairs(fx.env.tooltip.lines or {}) do out[#out + 1] = l end
    fx.env.Fire(frame, "OnLeave")
    return out
end

do
    local fx = Build({ atlases = "all", reputation = true })
    local UI = fx.ns.UI
    local hit = fx.win.controls.statusHit
    ok(fx.win.controls.status:GetText() ~= "", "the page shows a standing line")
    local tip = Tip(fx, hit)
    eq(#tip, 2, "the status line has an action tooltip")
    eq(tip[1].left, "Open in Reputation")
    local r, g, b = UI.Style.Color("gold")
    ok(tip[1].r == r and tip[1].g == g and tip[1].b == b, "gold verb")
    eq(tip[2].left, "Alliance Camp")
    r, g, b = UI.Style.Color("grey")
    ok(tip[2].r == r and tip[2].g == g and tip[2].b == b, "grey faction name")
    fx.env.Fire(hit, "OnClick", "LeftButton")
    eq(fx.ns.Hub.Current(), "reputation", "a click opens the Reputation page")
    eq(fx.repTarget and fx.repTarget.faction, 2586, "on the camp faction")
    local calls = 0
    local standing = fx.ns.WritState.Standing
    fx.ns.WritState.Standing = function(...) calls = calls + 1; return standing(...) end
    Tip(fx, hit); fx.env.Fire(hit, "OnClick", "LeftButton")
    eq(calls, 0, "hover and click do not read the standing")
    fx.ns.WritState.Standing = standing
    fx.Done()
end

do
    local fx = Build({ atlases = "all", reputation = true })
    _G.C_Reputation = { GetFactionDataByID = function() return { reaction = 5, currentStanding = 4000, currentReactionThreshold = 3000, nextReactionThreshold = 9000 } end }
    fx.P.Tick(); fx.Search("600")
    local tip = Tip(fx, fx.win.controls.statusHit)
    eq(#tip, 2, "no known name: the verb and a grey fallback line")
    eq(tip[1].left, "Open in Reputation")
    eq(tip[2].left, "The trade camp faction.")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local hit = fx.win.controls.statusHit
    eq(#Tip(fx, hit), 0, "without a Reputation section the line has no action tooltip")
    fx.env.Fire(hit, "OnClick", "LeftButton")
    eq(fx.ns.Hub.Current(), "writs", "and a click does nothing")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", reputation = true })
    _G.UnitFactionGroup = function() return nil end
    fx.Search("600")
    local hit = fx.win.controls.statusHit
    eq(#Tip(fx, hit), 0, "without a faction id the line is not a link")
    fx.env.Fire(hit, "OnClick", "LeftButton")
    eq(fx.ns.Hub.Current(), "writs", "and a click does nothing")
    fx.Done()
end
