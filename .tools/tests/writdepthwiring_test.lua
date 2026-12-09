local Setup = setfenv(assert(loadfile(".tools/tests/writdepthwiring_fixture.lua")), getfenv(1))()
local w = Setup()
local fx, P, env, A, B = w.fx, w.P, w.env, w.A, w.B
local spec, settings = fx.spec, w.settings

w.AHShow()
local button = w.AHButton()
ok(button ~= nil, "AH button created")
for _, child in ipairs(button.children) do
    if child.kind == "Texture" then child:SetAlpha(0) end
end
eq(button.market.rep.icon.alpha, 1, "late skin keeps rep icon visible")
eq(button.market.favor.icon.alpha, 1, "late skin keeps favor icon visible")
eq(button.market.sep.alpha, 1, "late skin keeps market separator visible")
fx.slash("")
local page, c = fx.win, fx.win.controls
ok(page ~= nil, "the hub page opened")
fx.Type("125")
w.Reopen()
ok(w.Summary():find("Press Search", 1, true), "idle until Search: " .. w.Summary())
eq(w.Rows(), 0, "opening does not calculate")
w.AHClose()
eq(fx.ns.Hub.IsShown(), true, "closing the AH leaves the hub open")
w.Search()
eq(#w.sent, 0, "no AH queries away from the AH")
env.Fire(c.box, "OnEnterPressed")
eq(P.LastResult(), nil, "Enter cannot search away from AH")
eq(#w.sent, 0, "Enter starts no offline queries")
eq(P.LastResult(), nil, "offline search does not calculate")

w.AHShow()
w.Search()
ok(w.Summary():find("0 of 2 items", 1, true), "progress: " .. w.Summary())
ok(w.Summary():find("Adding up AH listings...", 1, true), "loading view: " .. w.Summary())
eq(w.SearchLabel(), "Cancel", "Search turns into Cancel while it runs"); eq(w.SearchOn(), true, "Cancel is clickable")
local queried = #w.sent
env.combat = true
spec.options().liveMinQty.set(nil, 2)
eq(P.LastResult(), nil, "combat setting cancels active depth result")
w.Tick(); w.Tick()
eq(#w.sent, queried, "combat setting cancels pending depth queries")
env.combat = false
env.FireEvent("PLAYER_REGEN_ENABLED")
ok(w.Summary():find("Planner settings changed", 1, true), "the deferred refresh of a cancelled run asks for a new search: " .. w.Summary())
settings.liveMinQty = 1
w.Search()
queried = #w.sent
w.Search()
w.Tick(); w.Tick()
eq(#w.sent, queried, "Cancel stops the lookups at once")
eq(w.SearchLabel(), "Search", "back to Search")
eq(w.Rows(), 0, "cancelled first search has no completed result")
ok(not w.Summary():find("Adding up", 1, true), "no progress after Cancel")

w.Search()
queried = #w.sent
w.Away()
w.Tick(); w.Tick()
eq(#w.sent, queried, "leaving the page stops the lookups")
eq(P.LastResult(), nil, "an interrupted search is not shown again")
w.OpenHub()
w.Search()
queried = #w.sent
w.Click(c.favor)
w.Tick(); w.Tick()
eq(#w.sent, queried, "switching mode stops the running lookups")
eq(P.LastResult(), nil, "and no result of the other mode comes back")
eq(w.Rows(), 0, "Favor view stays idle")
w.Click(c.rep)
fx.Type("125")
local today = ns.WritHistory.Today()
local rows = {}
for d = 1, 6 do rows[#rows + 1] = { rawDay = tostring(today - d), minSeen = 40 } end
w.history = function(key)
    for _, id in ipairs({ A.itemID, A.writID, B.itemID, B.writID }) do
        if key == tostring(id) then return rows end
    end
    return {}
end
w.Search()
local baseCheck = P.LastResult().priceCheck
ok(baseCheck ~= nil and baseCheck.reason == nil, "scan result carries a real verdict")
eq(page.options[1].label:GetText(), "Cheapest", "options listed while loading")
eq(w.CreateOn(), false, "Create list disabled while calculating"); eq(w.SearchLabel(), "Cancel", "Cancel while calculating")
eq(page.options[1].entry.tooltipLines, nil, "no popup while calculating")
w.Answer()
local done = P.LastResult()
local pc = done.priceCheck
eq(pc.usualUnit, baseCheck.usualUnit, "usual unit kept by the finished depth run")
eq(pc.days, baseCheck.days); eq(pc.method, baseCheck.method)
ok(w.FirstRow():find(B.name, 1, true), "replanned onto the writ that is really cheaper")
for _, o in ipairs(done.options) do
    local from = o.from or done
    local plan = P.RepriceLines(o.plan, w.scan, from.input, from.bundleOf)
    local v = pc.byLevel[o.level]
    ok(v ~= nil, "verdict for the shown option at level " .. tostring(o.level))
    ok(v and math.abs(v.unit - plan.cost / plan.gain) < 1e-9, "verdict judges the shown plan at scan prices")
    local expected = ns.WritHistory.Verdict(plan.cost / plan.gain, pc.usualUnit, settings)
    eq(v and v.tier, expected.tier); eq(v and v.pct, expected.pct)
end
local opts = spec.options()
local beforeCombatQueries = #w.sent
env.combat = true
opts.countBank.set(nil, true)
eq(P.LastResult(), done, "combat settings preserve completed result")
ok(not w.Summary():find("search again to refresh", 1, true), "in combat nothing is redrawn until the deferral runs: " .. w.Summary())
w.Click(page.side.create)
eq(#w.sent, beforeCombatQueries, "combat invalidation starts no queries")
env.combat = false
env.FireEvent("PLAYER_REGEN_ENABLED")
ok(w.Summary():find("search again to refresh", 1, true), "deferred refresh shows stale state")
w.Search()
w.Answer()
local priorMarket = P.MarketResult()
local queriesBefore = #w.sent
opts.minDays.set(nil, 6)
ok(P.LastResult() ~= nil, "changing settings preserves the result")
ok(w.Summary():find("search again to refresh", 1, true), "settings change asks for a new search")
eq(#w.sent, queriesBefore, "settings change starts no AH queries")
ok(P.MarketResult() ~= priorMarket, "market recalculated on setting change")
ok(opts.minDays.desc:find("capped", 1, true) and opts.minDays.desc:find("across items", 1, true), "coverage description")
ok(opts.priceMethod.desc:find("weighted", 1, true) and opts.priceMethod.desc:find("falls back", 1, true), "price method description")
ok(opts.highAbove.desc:find("rounded", 1, true) and opts.highAbove.desc:find("overlap", 1, true), "threshold description")
w.Search()
w.Answer()
ok(not w.Summary():find("search again to refresh", 1, true), "a fresh result is not stale: " .. w.Summary())
priorMarket = P.MarketResult()
spec.onReset()
ok(P.LastResult() ~= nil, "profile reset preserves result")
ok(w.Summary():find("search again to refresh", 1, true), "profile reset asks for search")
ok(P.MarketResult() ~= priorMarket, "profile reset refreshes market")
eq(#w.sent, queriesBefore, "profile reset starts no queries")
w.Search()
w.Answer()
done = P.LastResult()
local cheapest = done.options[1]
ok(baseCheck.byLevel[cheapest.level].unit ~= pc.byLevel[cheapest.level].unit, "the scan plan's unit is not reused for the live plan")
eq(page.options[1].icon.iconName, ns.WritHistory.TIER_ICON[done.priceCheck.byLevel[cheapest.level].tier], "shown option row keeps its tier icon")
ok(not w.FirstRow():find("listed", 1, true), "no short mark: " .. w.FirstRow())
ok(page.options[1].right:GetText():find("3s 00c", 1, true), "real total: " .. page.options[1].right:GetText())
ok(not w.Summary():find("Adding up", 1, true), "progress cleared")
eq(w.Selected(), nil, "no option picked by default")
eq(w.SearchOn(), true, "Search enabled again"); eq(page.side.reset:IsEnabled(), true, "Reset enabled")
eq(w.CreateOn(), false, "Create list needs a picked option")
ok(w.CreateTip() and w.CreateTip():find("Pick an option", 1, true), "Create list explains: " .. tostring(w.CreateTip()))
fx.Pick(1)
eq(w.CreateOn(), true, "Create list enabled once an option is picked")
spec.onReset()
eq(w.Selected() ~= nil, true, "profile reset preserves the picked option")
fx.Pick(1)
local savedPlan = fx.charData.WritCratePlanner.plan
eq(savedPlan and savedPlan.target, "125", "target saved per character"); eq(savedPlan and savedPlan.mode, "rep")

w.Reopen()
eq(#w.sent, 0, "cached listings reused on reopen")
ok(w.FirstRow():find(B.name, 1, true), "cached run replans the same")

local retainedBeforeMode = P.LastResult()
w.Click(c.favor)
w.AHClose()
w.Reopen()
eq(P.LastResult(), retainedBeforeMode, "offline reopen restores result after mode change")
eq(c.box:GetText(), "125", "restored result restores target")
w.AHShow()
w.Click(c.favor)
w.Click(c.rep)
fx.Type("200")
w.Search()
w.Search()
eq(P.LastResult(), retainedBeforeMode, "cancel restores previous completed result")
eq(c.box:GetText(), "125", "cancel restores previous target")
eq(c.rep:GetText(), "Rep", "rep control remains available")

w.listings[B.itemID] = {}
w.Search()
ok(#w.sent > 0, "Search fetches live listings again")
w.Answer()
ok(w.FirstRow():find(A.name, 1, true), "writ whose item has none listed is avoided: " .. w.FirstRow())
ok(not w.FirstRow():find("listed", 1, true), "no 0-listed line: " .. w.FirstRow())
ok(page.options[1].right:GetText():find("51s 00c", 1, true), "real total: " .. page.options[1].right:GetText())

w.AHClose()
eq(fx.ns.Hub.Current(), "writs", "the page stays open when the AH closes")
w.AHShow()
w.Click(w.AHButton())
w.Answer()
w.AHClose()
eq(fx.ns.Hub.Current(), "writs", "and when it was opened from the AH button")
fx.Done()
