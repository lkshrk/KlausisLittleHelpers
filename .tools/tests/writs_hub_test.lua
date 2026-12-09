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
    ok(row ~= nil, "the feature has a Helpers row")
    eq(row.title, "Writ & Crate Planner")
    ok(row.open ~= nil, "with an Open")
    ok(row.toggle == nil, "and no Start or Stop")
    ok(row.settings ~= nil, "and the Settings gear")
    ok(Sections():find("writs", 1, true), "the Writs section is listed: " .. Sections())
    row.open()
    eq(ns.Hub.Current(), "writs", "Open is the section")
    fx.Done()
end

do
    local fx = Build({ atlases = "all", feature = true, helpers = true, noOpen = true, ahOpen = false, usable = false })
    fx.hubfx.SetLoaded("Auctionator", true)
    fx.Enable()
    ok(ns.Hub.Open("writs"), "the hub opens on Writs with an unusable API")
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
    eq(row.state, "Requires: Auctionator", "a missing required addon says so on its row")
    ok(not Sections():find("writs", 1, true), "and the section is not listed")
    eq(ns.Hub.Open("writs"), false, "the hub does not open it")
    eq(fx.printed[#fx.printed], "Writs is not available.", "and says so")
    fx.Done()
end
