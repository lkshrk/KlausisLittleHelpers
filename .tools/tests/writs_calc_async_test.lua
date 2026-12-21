local Setup = setfenv(assert(loadfile(".tools/tests/writdepthwiring_fixture.lua")), getfenv(1))()
local w = Setup()
local fx, P, env = w.fx, w.P, w.env
local Async, KEY = fx.ns.Async, P.CALC_KEY
eq(KEY, "KLH_WritCalc")

local function Digest(r)
    local parts = {}
    for _, o in ipairs(r and r.options or {}) do
        parts[#parts + 1] = ("%s:%s:%s:%d"):format(tostring(o.level), tostring(o.plan.cost), tostring(o.plan.gain), #o.plan.lines)
    end
    return table.concat(parts, " ")
end

local function Settle()
    for _ = 1, 50 do
        local id = w.sent[#w.sent]
        if id then
            w.sent[#w.sent] = nil
            env.FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", id)
        end
        env.RunTimers(1)
        if #w.sent == 0 and #env.timers == 0 and not Async.Running(KEY) then break end
    end
end

local minQty = w.settings.liveMinQty
w.AHShow()
fx.slash("")
fx.Type("125")
w.Search()
Settle()
local ref = Digest(P.LastResult())
local function MarketDigest(m)
    local parts = {}
    for _, which in ipairs({ "rep", "favor" }) do
        local x = m and m[which] or {}
        parts[#parts + 1] = table.concat({ which, tostring(x.unit), tostring(x.usualUnit), tostring(x.tier),
            tostring(x.reason), tostring(x.count), tostring(x.total), tostring(x.days) }, ":")
    end
    return table.concat(parts, " ")
end

ok(ref ~= "", "the synchronous search has options: " .. ref)
local completed = P.CompletedResult()

local now = 0
_G.debugprofilestop = function() now = now + 1; return now end

w.Search()
eq(Async.Running(KEY), true, "with a frame budget the calculation runs as a job")
ok(w.Summary():find("Working out the cheapest plan", 1, true), "calculating view: " .. w.Summary())
eq(w.SearchLabel(), "Cancel", "Search turns into Cancel while it calculates")
eq(w.CreateOn(), false, "no list while calculating")
w.Search()
eq(Async.Running(KEY), false, "Cancel stops the job")
eq(w.SearchLabel(), "Search", "back to Search after Cancel")
eq(P.LastResult(), completed, "Cancel shows the last completed result again")
env.RunTimers(1)
eq(P.LastResult(), completed, "a cancelled job never draws")

w.Search()
w.Away()
eq(Async.Running(KEY), false, "hiding the page stops the job")
env.RunTimers(1)
w.OpenHub()

w.Search()
P.Reset()
eq(Async.Running(KEY), false, "Reset stops the job")
fx.Type("125")

w.Search()
fx.spec.options().liveMinQty.set(nil, (minQty or 10) + 1)
eq(Async.Running(KEY), false, "a settings change stops the job")
env.RunTimers(1)

w.Search()
w.AHClose()
eq(Async.Running(KEY), false, "closing the AH stops the job")
w.AHShow()
env.RunTimers(1)
fx.spec.options().liveMinQty.set(nil, minQty)
env.RunTimers(1)
fx.Type("125")

local calls, spanned, finished = 0, 0, 0
local run = Async.Run
Async.Run = function(key, fn, onDone)
    if key ~= KEY then return run(key, fn, onDone) end
    calls = calls + 1
    run(key, fn, function(...)
        finished = finished + 1
        return onDone(...)
    end)
    if Async.Running(key) then spanned = spanned + 1 end
end
w.Search()
P.Search()
eq(Async.Running(KEY), true, "a new Search restarts the job")
Settle()
Async.Run = run
ok(calls >= 3, "the search and at least one AH depth round calculate as jobs: " .. calls)
eq(spanned, calls, "every calculation spans frames")
eq(finished, calls - 1, "only the restarted search and its depth rounds finish")
eq(Digest(P.LastResult()), ref, "the job finds the same options as the synchronous search")
eq(P.CompletedResult(), P.LastResult(), "the job's result is completed")

local MARKET = P.MARKET_KEY
eq(MARKET, "KLH_WritMarket")
local today = fx.ns.Prices.Provider().today()
w.history = function(key)
    local id, rows = tonumber(key), {}
    for d = 1, 10 do rows[d] = { rawDay = tostring(today - d), minSeen = 50 + (id * 7 + d * 13) % 300, available = 5 } end
    return rows
end
_G.debugprofilestop = nil
P.RefreshMarket()
local refMarket = MarketDigest(P.MarketResult())
ok(P.MarketResult().rep.unit ~= nil and P.MarketResult().rep.usualUnit ~= nil, "the market has a verdict to compare: " .. refMarket)
_G.debugprofilestop = function() now = now + 5; return now end
P.ForgetMarket()
P.RefreshMarket()
eq(Async.Running(MARKET), true, "the market index runs as a job across frames")
eq(P.MarketResult(), nil, "nothing is painted before it ends")
env.RunTimers(1)
eq(Async.Running(MARKET), false)
eq(MarketDigest(P.MarketResult()), refMarket, "the job finds the same market index")
P.RefreshMarket()
P.ForgetMarket()
eq(Async.Running(MARKET), false, "forgetting the market cancels its job")
env.RunTimers(1)
eq(P.MarketResult(), nil, "a cancelled market job never paints")
