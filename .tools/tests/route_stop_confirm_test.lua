assert(setfenv(assert(loadfile(".tools/tests/routeevents_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
addon("Core/UI/Confirm.lua")
local St = ns.RouteState
_G.CANCEL = "Cancel"
_G.StaticPopupDialogs = {}
local combat = false
Stub({ InCombatLockdown = function() return combat end })

local popups = {}
Stub({ StaticPopup_Show = function(key, text, _, data) popups[#popups + 1] = { key = key, text = text, data = data }; return {} end })
local function Shown() return popups[#popups] end
local function Accept() local p = Shown(); StaticPopupDialogs[p.key].OnAccept(nil, p.data) end
local function Cancel() local p = Shown(); StaticPopupDialogs[p.key].OnCancel(nil, p.data) end
local function Last() return printed[#printed] end

local function PlanOf(n)
    local route = {}
    for i = 1, n do route[i] = Leg("S" .. i, 9 + i / 100, { 100 + i }) end
    return { start = Point("start", "Start", 0, 0), route = route }
end

RP.Start(PlanOf(9)); eq(RP.ConfirmStop(), true)
eq(Shown().key, "KLH_STOP_ROUTE"); eq(Shown().text, "Stop the route? Its 9 stops are removed.")
eq(StaticPopupDialogs.KLH_STOP_ROUTE.button1, "Stop"); eq(StaticPopupDialogs.KLH_STOP_ROUTE.button2, "Cancel")
Cancel(); eq(RP.LegCount(), 9, "Cancel keeps the route")
RP.ConfirmStop(); Accept(); eq(RP.LegCount(), 0, "Stop removes it"); eq(Last(), "Route stopped.")

RP.Start(PlanOf(1)); RP.ConfirmStop(); eq(Shown().text, "Stop the route? Its 1 stop is removed.")
RP.SkipLeg(St.legs[1]); Accept()
eq(Last(), "Route complete.", "a route that ended while the popup was open is not touched")

RP.Start(PlanOf(3)); RP.ConfirmStop(); RP.Start(PlanOf(4)); Accept()
eq(RP.LegCount(), 4, "nor is a route that replaced it")

RP.Abort()
local before = #popups
eq(RP.ConfirmStop(), false, "no route, no popup"); eq(#popups, before)

RP.Start(PlanOf(2)); for _, leg in ipairs(St.legs) do leg.done = true end
before = #popups
eq(RP.Active(), true); eq(RP.LegCount(), 0)
eq(RP.ConfirmStop(), false, "legs all done: nothing shown"); eq(#popups, before)
eq(RP.Active(), false, "and the route ends without asking")

combat = true; RP.Start(PlanOf(2)); RP.ConfirmStop(); Accept()
eq(RP.LegCount(), 0, "it works in combat")
combat = false

eq(winOpts.onStop, RP.ConfirmStop, "the strip asks")

local features = {}
local register = ns.RegisterFeature
ns.RegisterFeature = function(spec) features[spec.key] = spec end
addon("Features/TurnInRoute/TurnInRoute.lua")
ns.RegisterFeature = register
local T = ns.TurnInRoute
local menu = T.MenuItems({}, true)
eq(menu[2].text, "Stop route")
RP.Start(PlanOf(2)); before = #popups
menu[2].onClick()
eq(#popups, before + 1); eq(Shown().key, "KLH_STOP_ROUTE", "the map menu asks")
eq(RP.LegCount(), 2, "and keeps the route until accepted")
before = #popups
features.TurnInRoute.hub.helper.toggle()
eq(#popups, before + 1); eq(Shown().key, "KLH_STOP_ROUTE", "the Helpers Stop asks")
RP.Abort()
Cleanup()
