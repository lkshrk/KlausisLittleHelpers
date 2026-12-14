local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()

local function Row(key)
    for _, g in ipairs(ns.HubHelpers.Groups()) do
        for _, row in ipairs(g.rows) do
            if row.key == key then return row end
        end
    end
end

local function Sections()
    local ids = {}
    for _, s in ipairs(ns.Hub.Sections()) do ids[#ids + 1] = s.id end
    return table.concat(ids, ",")
end

do
    local fx = Build({ atlases = "all", feature = true, helpers = true, noOpen = true, ahOpen = false })
    fx.hubfx.SetLoaded("Auctionator", true)
    fx.Enable()
    local row = Row("WritCratePlanner")
    eq(row, nil, "planner is not a tracker")
    ok(not Sections():find("writs", 1, true), "no Writs section")
    fx.spec.launcher.onClick()
    eq(fx.P.ViewShown(), true, "launcher opens sidecar")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, helpers = true, noOpen = true, ahOpen = false, usable = false })
    fx.hubfx.SetLoaded("Auctionator", true)
    fx.Enable()
    fx.Open("writs")
    eq(fx.win.empty:IsShown(), true, "the page shows its empty state")
    eq(fx.win.body:IsShown(), false)
    local why = select(2, fx.P.Usable())
    ok(type(why) == "string" and why ~= "", "there is a why text")
    eq(fx.win.empty.heading:GetText(), why, "the empty state says it")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, helpers = true, noOpen = true, ahOpen = false })
    fx.hubfx.SetLoaded("Auctionator", false)
    fx.hubfx.SetRunning("WritCratePlanner", false)
    local row = Row("WritCratePlanner")
    eq(row, nil, "planner is not a tracker")
    ok(not Sections():find("writs", 1, true), "and the section is not listed")
    eq(ns.Hub.Open("writs"), false, "the hub does not open it")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, helpers = true, noOpen = true, ahOpen = false })
    local P = fx.P
    local realResult, market = P.MarketResult, nil
    P.MarketResult = function() return market end
    eq(P.HubToday(), nil, "no market, no line")
    market = { rep = { tier = "cheap", pct = -0.12 } }
    local line = P.HubToday()[1]
    eq(line.text, "Writ market"); eq(line.detail, "Rep writs 12% below usual"); eq(line.value, "-12%"); eq(line.valueColor, "green")
    eq(line.icon, "hubWrits"); eq(line.section, nil); ok(line.action and line.action.run); eq(line.color, nil)
    ok(ns.HubContract.Line(line), "the line passes the contract")
    ok(type(line.action.detail) == "string" and #line.action.detail > 0, "the action has its own grey detail")
    market = { rep = { tier = "ok", pct = 0 }, favor = { tier = "cheap", pct = -0.3 } }
    eq(P.HubToday()[1].detail, "Favor crates 30% below usual")
    local realQuests, doneAll = _G.C_QuestLog, false
    local asked = 0
    _G.C_QuestLog = { IsQuestFlaggedCompleted = function(id)
        asked = asked + 1
        return doneAll or id ~= ns.Data.Writs[#ns.Data.Writs].questID
    end }
    market = { rep = { tier = "cheap", pct = -0.12 } }
    eq(P.HubToday()[1].detail, "Rep writs 12% below usual", "one writ left: the rep line shows")
    ok(asked > 0)
    doneAll = true
    eq(P.HubToday(), nil, "every writ done: no rep line")
    market = { rep = { tier = "cheap", pct = -0.12 }, favor = { tier = "cheap", pct = -0.3 } }
    eq(P.HubToday()[1].detail, "Favor crates 30% below usual", "the crates line still shows then")
    _G.C_QuestLog = realQuests
    market = { rep = { tier = "high", pct = 0.2 }, favor = { tier = "ok", pct = 0 } }
    eq(P.HubToday(), nil, "no cheap market, no line")
    market = { rep = { tier = "cheap" } }
    eq(P.HubToday(), nil, "no percentage, no line")
    local owner
    for _, e in ipairs(ns.Hub.Entries()) do if e.key == "WritCratePlanner" then owner = e end end
    ok(owner and owner.hub.today == P.HubToday, "the feature registers it")
    P.MarketResult = realResult
    fx.Done()
end
