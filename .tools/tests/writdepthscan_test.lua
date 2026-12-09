local Setup = setfenv(assert(loadfile(".tools/tests/writdepthwiring_fixture.lua")), getfenv(1))()
local w = Setup()
local fx, P, env, A, B = w.fx, w.P, w.env, w.A, w.B
local settings = w.settings

w.AHShow()
fx.Open("writs")
local page, c = fx.win, fx.win.controls
fx.Type("125")
w.listings[B.itemID] = {}
w.listings[A.writID][1].unitPrice = 1
w.Search()
w.Answer()
ok(P.LastResult() ~= nil, "a live search completes")

w.AHClose()
w.AHShow()
w.Search()
local first = w.sent[#w.sent]
w.sent[#w.sent] = nil
w.Event("COMMODITY_SEARCH_RESULTS_UPDATED", first)
local previous = P.LastResult()
w.AHClose()
ok(P.LastResult() ~= previous, "AH close discards incomplete result")
local retained = P.LastResult()
fx.Pick(1)
eq(P.LastResult(), retained, "offline navigation preserves completed result")
env.Fire(c.box, "OnEnterPressed")
eq(P.LastResult(), retained, "offline Enter preserves completed result")
w.Tick()
w.Event("COMMODITY_SEARCH_RESULTS_UPDATED", A.itemID)
eq(#w.sent, 0, "nothing queried after close")

w.AHShow()
w.ages[A.writID], w.ages[A.itemID], w.ages[B.writID], w.ages[B.itemID] = 5, 0, 0, 0
w.Search()
w.Answer()
ok(not w.FirstRow():find(A.name, 1, true), "item missing from the last scan leaves its writ out: " .. w.FirstRow())
w.ages[A.writID], w.ages[A.itemID], w.ages[B.writID], w.ages[B.itemID] = 3, 3, 3, 3
w.Search()
w.Answer()

fx.Pick(1)
eq(page.options[1].selected, true, "clicking an option picks it")
eq(w.CreateOn(), true, "still picked: Create list enabled")
ok(#page.headers > 0, "zone headers are clickable")
local before = w.Rows()
env.Fire(page.headers[1], "OnClick")
ok(w.Rows() < before, "clicking an open zone folds it")
local folded = w.Rows()
fx.spec.onReset()
eq(w.Rows(), folded, "profile reset preserves the folded group")
env.Fire(page.headers[1], "OnClick")
eq(w.Rows(), before, "clicking again opens it")
fx.Pick(1)

w.AHShow()
_G.Auctionator.State = { IncrementalScanFrameRef = { doingFullScan = true } }
w.ClearSent()
w.Search()
eq(#w.sent, 0, "no search while Auctionator scans")
ok(w.Summary():find("Waiting for Auctionator", 1, true), "waiting instead of calculating: " .. w.Summary())
eq(w.SearchLabel(), "Cancel", "a waiting search can be cancelled")
w.Search()
eq(w.SearchLabel(), "Search"); eq(w.SearchOn(), false, "Search disabled while Auctionator scans")
ok(w.SearchTip() and w.SearchTip():find("Auctionator is scanning", 1, true), "disabled Search explains why")
w.Search()
eq(#w.sent, 0, "no AH queries while Auctionator scans")
ok(P.LastResult() and P.LastResult().waiting, "the search is queued behind the scan")
_G.Auctionator.State.IncrementalScanFrameRef.doingFullScan = false
eq(P.SyncScanState(), true, "scan end noticed")
eq(w.SearchOn(), true, "Search unlocks when the scan ends")
ok(#w.sent > 0, "the queued search starts by itself when the scan ends")
ok(not P.LastResult().waiting, "and is no longer waiting")
w.Answer()
ok(w.Rows() > 0, "results after the scan")
_G.Auctionator.State.IncrementalScanFrameRef.doingFullScan = true
eq(P.SyncScanState(), true, "scan noticed while the page just sits open")
eq(w.SearchOn(), false, "Search disabled as soon as a scan starts")
eq(P.SyncScanState(), false, "no redraw while nothing changes")
_G.Auctionator.State.IncrementalScanFrameRef.doingFullScan = false
eq(P.SyncScanState(), true); eq(w.SearchOn(), true, "and enabled again when it ends")
ok(not w.Summary():find("Waiting for Auctionator", 1, true), "calculation runs after the scan")
ok(w.Rows() > 0, "results kept after the scan")

local started = 0
local ref = _G.Auctionator.State.IncrementalScanFrameRef
ref.IsAutoscanReady = function() return true end
ref.InitiateScan = function(self) self.doingFullScan = true; started = started + 1 end
w.AHShow()
w.ClearSent()
w.Search()
eq(started, 1, "outdated Auctionator data: its scan is started first")
eq(#w.sent, 0, "no lookups before the refresh")
ok(w.Summary():find("Refreshing outdated Auctionator prices", 1, true), w.Summary())
ref.IsAutoscanReady = function() return false end
ref.doingFullScan = false
P.SyncScanState()
eq(started, 1, "one refresh only")
ok(w.Rows() > 0, "search runs on the fresh prices")
ref.IsAutoscanReady, ref.InitiateScan = nil, nil

fx.env.Fire(page.side.reset, "OnClick")
eq(w.Rows(), 0, "Reset clears the results")
eq(fx.charData.WritCratePlanner.plan.target, "", "Reset clears the saved target")

fx.Type("125")
w.Search()
w.Answer()
ok(w.Rows() > 0, "result before turning in")
w.Reopen()
ok(w.Rows() > 0, "nothing changed: reopening shows the last result")
local rep = 100
_G.C_Reputation = { GetFactionDataByID = function()
    return { reaction = 5, currentStanding = 4000 + rep, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
end }
w.Reopen()
ok(w.Rows() > 0, "rep gained since the search: completed result retained")
eq(c.box:GetText(), "25", "target shrinks by the rep gained")
_G.C_Reputation = { GetFactionDataByID = function()
    return { reaction = 5, currentStanding = 4130, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
end }
w.Reopen()
eq(c.box:GetText(), "", "target reached: field cleared")

settings.liveMinQty = 10
fx.Type("125")
w.AHShow()
w.ClearSent()
w.Search()
eq(#w.sent, 0, "single writs and items are not checked live")
ok(w.Rows() > 0, "result straight from scan prices")
settings.liveMinQty = 1
w.Search()
ok(#w.sent > 0, "with the threshold at 1 the same items are checked")
w.Answer()

local MP = P
w.AHClose()
w.AHShow()
w.Tick()
local firstMarket = MP.MarketResult()
ok(firstMarket ~= nil and firstMarket.rep ~= nil and firstMarket.favor ~= nil, "the market index is computed when the AH opens")
local watcher = w.Watcher()
ok(watcher ~= nil, "the AH watches Auctionator's scan state")
local scanRef = _G.Auctionator.State.IncrementalScanFrameRef
scanRef.doingFullScan = true
watcher.scripts.OnUpdate(watcher, 1)
eq(MP.MarketResult(), firstMarket, "nothing is recomputed while Auctionator scans")
scanRef.doingFullScan = false
watcher.scripts.OnUpdate(watcher, 1)
ok(MP.MarketResult() ~= firstMarket, "and it is computed again when the scan finishes")
local second = MP.MarketResult()
watcher.scripts.OnUpdate(watcher, 1)
eq(MP.MarketResult(), second, "no recompute without a new scan")
w.AHClose()
eq(watcher.scripts.OnUpdate, nil, "the watcher stops when the AH closes")
fx.Done()
