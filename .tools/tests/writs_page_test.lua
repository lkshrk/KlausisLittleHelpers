local Build = setfenv(assert(loadfile(".tools/tests/writs_page_fixture.lua")), getfenv(1))()
local W = assert(loadfile(".tools/tests/repfinder_walk.lua"))()

local function Point(o, name)
    for _, p in ipairs(o.points or {}) do
        if p[1] == name then return p end
    end
end

local function Shown(list)
    local n = 0
    for _, o in ipairs(list) do if o.shown ~= false then n = n + 1 end end
    return n
end

local function Planned(fx, text)
    fx.Search(text or "600")
    fx.Complete()
    return fx.P.LastResult()
end

do
    local fx = Build({ atlases = "all" })
    local L, WP, P = fx.ns.UI.Layout, fx.ns.WritPage, fx.P
    local page = fx.win
    eq(page:GetWidth(), 800); eq(page:GetHeight(), 470, "the page fills the hub's page host")
    eq(P.Window() ~= nil, true)
    eq(WP.HubSection, nil, "no hub section")
    local c = Point(page.controls, "TOPLEFT")
    eq(c[2], page); eq(c[4], L.PAD); eq(c[5], -L.PAD, "idle controls sit at the top left like the results view")
    eq(page.controls:GetWidth(), 800 - 2 * L.PAD)
    eq(page.rule:GetHeight(), 1, "a 1 px rule under the controls")
    local r = Point(page.rule, "TOPLEFT")
    eq(r[2], page.controls); eq(r[3], "BOTTOMLEFT"); eq(r[5], -L.ROW_GAP)
    local left = Point(page.left, "BOTTOMLEFT")
    eq(left[2], page); eq(left[4], L.PAD, "the left column at x 14"); eq(left[5], L.BOTTOM)
    eq(page.left:GetWidth(), 378)
    local side = Point(page.side, "TOPRIGHT")
    eq(side[2], page.rule); eq(side[3], "BOTTOMRIGHT"); eq(side[5], -L.ROW_GAP, "the plan pane under the rule")
    eq(page.side:GetWidth(), 378)
    eq(page.left:GetWidth() + WP.UI.Layout.COLUMN_GAP + page.side:GetWidth(), 800 - 2 * L.PAD, "the columns fill the page between the two PADs")
    eq(page.side.reset:IsShown(), false, "idle has no floating Reset")
    eq(page.side.create:IsShown(), false, "idle has no floating Create list")
    eq(page.left:IsShown(), false, "idle hides the empty options panel")
    eq(page.pin, nil, "the page has no pinned rows and no way back button")

    local result = Planned(fx)
    ok(#result.options >= 2, "the search made options: " .. #result.options)
    eq(fx.queue.pending, nil, "the stub queue finished")
    eq(#page.options, #result.options, "the left list shows one option row each")
    eq(#page.headers, 0, "and no group yet")
    eq(page.options[1].label:GetText(), "Cheapest")
    eq(page.side.create:IsEnabled(), false, "Create waits for a pick")
    ok(page.side.summary:GetText():find("Calculated:", 1, true), "the summary says when it was calculated")

    fx.Pick(1)
    eq(#page.options, #result.options, "the option rows stay at the top of the list")
    eq(page.options[1].selected, true, "the picked one shows the selection"); eq(page.options[2].selected, false)
    eq(page.options[1].label:GetText(), "Cheapest")
    ok(#page.headers >= 2, "one zone header per group: " .. #page.headers)
    for _, h in ipairs(page.headers) do
        eq(W.Kind(h), "zoneHeader"); eq(h.collapsed, false, "groups start open")
    end
    local lastOption, firstHeader = Point(page.options[#page.options], "TOPLEFT")[5], Point(page.headers[1], "TOPLEFT")[5]
    eq(firstHeader, lastOption - page.options[#page.options]:GetHeight() - L.GROUP_GAP, "the groups follow the options")
    ok(#page.lines >= #page.headers, "every open group lists its lines: " .. #page.lines)
    local first = page.side.area.pools.line.all[1]
    eq(first.left:GetText(), "Cost", "the plan pane starts with the cost")
    eq(page.side.create:IsEnabled(), true, "Create is active once an option is picked")
    eq(P.DrawState(P.LastResult()).createOn, true, "the draw state says so")

    local lines, before = page.lines, #page.lines
    fx.env.Fire(page.headers[1], "OnClick")
    ok(#page.lines < before, "clicking a header folds its group")
    eq(page.headers[1].collapsed, true, "col")
    fx.env.Fire(page.headers[1], "OnClick")
    eq(#page.lines, before, "and again opens it")
    ok(lines ~= page.lines, "the rows are redrawn")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P, page = fx.P, fx.win
    local completed = Planned(fx, "600")
    fx.Pick(1)
    eq(P.CompletedResult(), completed)
    fx.Search("600")
    ok(fx.queue.pending ~= nil, "a second search is mid-run")
    ok(page.side.summary:GetText():find("Adding up", 1, true), "the page shows the progress")
    eq(fx.queue.cancelled, false)
    fx.Open(fx.hubfx.Other())
    eq(fx.queue.cancelled, true, "leaving the page cancels the running queue")
    eq(P.LastResult(), completed, "and the completed result is the last one again")
    fx.Open("writs")
    ok(not page.side.summary:GetText():find("Adding up", 1, true), "coming back shows no progress: " .. page.side.summary:GetText())
    eq(page.controls.box:GetText(), "600", "the amount survives")
    eq(P.LastResult(), completed)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P, page = fx.P, fx.win
    local completed = Planned(fx, "600")
    fx.Pick(2)
    local pick = P.state.pick
    ok(pick ~= nil, "an option is picked")
    local rows = #page.lines
    fx.Open(fx.hubfx.Other())
    fx.Open("writs")
    eq(page.controls.box:GetText(), "600", "the target survives a visit to another page")
    eq(P.state.pick, pick, "so does the picked option")
    eq(page.options[2].selected, true, "the pick is still shown"); eq(#page.lines, rows, "and the plan rows")
    eq(P.LastResult(), completed)
    fx.env.Fire(page.headers[1], "OnClick")
    local folded = #page.lines
    fx.Open(fx.hubfx.Other())
    fx.Open("writs")
    eq(#page.lines, folded, "a folded group stays folded")

    P.OnAHClosed()
    P.OnAHOpened()
    local text = page.side.summary:GetText()
    ok(text:find("Calculated:", 1, true), "after an auction house close and reopen the summary still says when: " .. text)
    ok(text:find("Prices may have changed", 1, true), "and that prices may have changed: " .. text)
    eq(fx.win:IsShown(), true, "closing the auction house never hides the page")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P, page, UI = fx.P, fx.win, fx.ns.UI
    page.controls.box:SetFocus()
    eq(page.controls.box:HasFocus(), true)
    fx.Open(fx.hubfx.Other())
    eq(page.controls.box:HasFocus(), false, "hiding the page clears the amount box's focus")

    local draws, states = 0, 0
    local state = P.DrawState
    P.DrawState = function(...) states = states + 1; return state(...) end
    local old = P.SetView({ Ready = function() return false end, IsShown = function() return true end, TargetText = function() return "5" end,
        SetTargetText = function() end, Draw = function() draws = draws + 1 end })
    P.Open()
    P.Show({ idle = true, mode = "rep", standing = {}, cands = { unpriced = {} }, input = {} })
    eq(draws, 0, "a view that is not ready gets no Draw"); eq(states, 0, "and no draw state is built for it")
    P.SetView(old)
    P.DrawState = state
    ok(UI ~= nil)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    local calls = 0
    fx.ns.WritState.Snapshot = function() calls = calls + 1; error("dashboard read snapshot") end
    P.MarketIndex = function() calls = calls + 1; error("dashboard built market index") end
    eq(P.HubToday(), nil)
    P.MarketResult = function() return { rep = { tier = "cheap", pct = -0.12 } } end
    eq(P.HubToday()[1].value, "-12%")
    eq(calls, 0, "the dashboard reads the cache only")
    fx.Done()
end

do
    local fx = Build({ usable = false })
    local page = fx.win
    ok(page.empty.shown, "an unusable Auctionator API shows the empty state")
    eq(page.empty.heading:GetText(), "Auctionator's API changed; update Auctionator or Klausi's Little Helpers.")
    eq(page.body.shown, false, "and hides the controls")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local page = fx.win
    local shown = Shown(page.side.area.pools.line and page.side.area.pools.line.all or {})
    eq(shown, 0, "idle: no plan lines")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local page = fx.win
    fx.Search("600")
    ok(fx.queue.pending ~= nil)
    fx.Open("writs")
    eq(fx.queue.cancelled, false, "a repeated show keeps the running lookup")
    ok(page.side.summary:GetText():find("Adding up", 1, true), "and the adding up text: " .. page.side.summary:GetText())
    fx.Complete()
    fx.Pick(1)
    fx.Open("writs")
    eq(page.options[1].selected, true, "a repeated show keeps the pick")
    fx.Open(fx.hubfx.Other())
    fx.Open("writs")
    eq(page.options[1].selected, true, "and so does a visit elsewhere")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P, page = fx.P, fx.win
    Planned(fx)
    fx.Pick(1)
    page.list:SetHeight(100)
    page.list:SetContentHeight(2000)
    page.list:SetScroll(40)
    fx.Open("writs")
    page.list:SetContentHeight(2000)
    eq(page.list:GetScroll(), 40, "a repeated show keeps the scroll")
    P.Show(P.LastResult())
    page.list:SetContentHeight(2000)
    eq(page.list:GetScroll(), 40, "a redraw keeps it")
    fx.Pick(2)
    eq(page.list:GetScroll(), 0, "another pick starts at the top")
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    Planned(fx)
    local draws = 0
    local state = P.DrawState
    P.DrawState = function(...) draws = draws + 1; return state(...) end
    P.Tick()
    eq(draws, 0, "a tick with nothing changed draws nothing")
    _G.C_Reputation = { GetFactionDataByID = function()
        return { reaction = 5, currentStanding = 4100, currentReactionThreshold = 3000, nextReactionThreshold = 9000 }
    end }
    P.Tick(); P.Tick(); P.Tick()
    eq(draws, 1, "a result gone stale is redrawn once, not on every tick")
    P.DrawState = state
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    local refreshes = 0
    local refresh = fx.ns.Hub.Refresh
    fx.ns.Hub.Refresh = function(...) refreshes = refreshes + 1; return refresh(...) end
    P.RefreshMarket()
    ok(P.MarketResult() ~= nil, "the market was computed")
    ok(refreshes >= 1, "a new market result refreshes the hub's rail")
    local n = refreshes
    P.ForgetMarket()
    ok(refreshes > n, "forgetting it does too")
    fx.ns.Hub.Refresh = refresh
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    local ok1, text = P.Usable()
    eq(ok1, true, "usable"); eq(text, nil)
    fx.Done()
    local no = Build({ usable = false })
    ok1, text = no.P.Usable()
    eq(ok1, false)
    eq(text, "Auctionator's API changed; update Auctionator or Klausi's Little Helpers.")
    no.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P = fx.P
    local opens, open = 0, P.Open
    Planned(fx)
    P.Open = function(...) opens = opens + 1; return open(...) end
    fx.Open(fx.hubfx.Other())
    fx.Open("writs")
    eq(opens, 1, "coming back to the page runs P.Open again")
    fx.Open("writs")
    eq(opens, 1, "a repeated open without leaving does not")
    P.Open = open
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local UI, H = fx.ns.UI, fx.ns.WritHistory
    local tex = fx.win:CreateTexture(nil, "ARTWORK")
    local n = 0
    for tier, name in pairs(H.TIER_ICON) do
        n = n + 1
        ok(UI.Textures.NAMES[name] ~= nil, tier .. ": " .. name .. " is a Textures name")
        ok(UI.Textures.Apply(tex, name), tier .. ": " .. name .. " resolves")
        ok(H.TIER_COLOR[tier] ~= nil, tier .. " has a colour")
    end
    eq(n, 3)
    fx.Done()
end

do
    local fx = Build({ atlases = "all" })
    local P, c = fx.P, fx.win.controls
    ok(c.arrow:GetFrameLevel() > c.box:GetFrameLevel(), "the standing arrow sits above the edit box")
    local items = P.StandingItems()
    local honored, reached
    for _, item in ipairs(items) do
        if item.text == "Honored" then honored = item end
        if item.disabled and item.right == "reached" then reached = item end
    end
    ok(honored and not honored.disabled, "a standing not reached yet can be picked")
    eq(honored.right, "5,000")
    ok(reached, "a standing already reached is listed but disabled")
    honored.onClick()
    eq(c.box:GetText(), "5000", "picking a standing fills in the reputation needed")
    local r = P.LastResult()
    ok(r and (r.progress or r.waiting or r.options), "and starts the search at the auction house")
    fx.Done()
end
