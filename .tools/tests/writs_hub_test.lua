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

