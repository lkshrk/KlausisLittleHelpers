local G = assert(loadfile(".tools/tests/hub_grid.lua"))()
local W = dofile(".tools/tests/repfinder_walk.lua")

local EXEMPT = W.Allow({
    { "helpers", "until phase 7" },
    { "reputation", "keeps its nav row and 109 px header; the spec leaves it off the grid" },
})

local RHYTHM = W.Allow({})

local STAND_INS = W.Allow({
    { "other", "hub_fixture.Other(): an empty stand-in section the fixtures switch to" },
})

local REAL = { today = "today_page_fixture", helpers = "hub_pages_fixture", reputation = "repfinder_window_fixture",
    books = "books_window_fixture", route = "route_page_fixture", crafting = "crafting_page_fixture",
    icons = "icon_page_fixture", bossnotes = "bossnotes_page_fixture", features = "features_page_fixture" }

local FIXTURES = {
    { "hub_pages_fixture", {} },
    { "today_page_fixture", {} },
    { "repfinder_window_fixture", {} },
    { "books_window_fixture", { atlases = "all" } },
    { "route_page_fixture", {} },
    { "crafting_page_fixture", {} },
    { "icon_page_fixture", {} },
    { "bossnotes_page_fixture", {} },
    { "features_page_fixture", {} },
}

local function Page(hub)
    for _, c in ipairs(hub.pageHost.children) do
        if c.shown ~= false and c.kind ~= "Texture" and c.kind ~= "FontString" then return c end
    end
end

local seen = {}
for _, spec in ipairs(FIXTURES) do
    local Build = setfenv(assert(loadfile(".tools/tests/" .. spec[1] .. ".lua")), getfenv(1))()
    local fx = Build(spec[2])
    local Hub = fx.ns.Hub
    for _, section in ipairs(Hub.Sections()) do
        local id = section.id
        local stub = (REAL[id] and REAL[id] ~= spec[1]) or (not REAL[id] and STAND_INS.Match(id))
        if not stub then
            seen[id] = spec[1]
            ok(Hub.Open(id), spec[1] .. ": " .. id .. " opens")
            local page = Page(Hub.Frame())
            ok(page ~= nil, spec[1] .. ": " .. id .. " shows a page")
            if page then
                local f = G.Judge(id, page, fx.ns.UI, EXEMPT, RHYTHM)
                eq(#f, 0, spec[1] .. ": " .. id .. " is gridded or exempt: " .. table.concat(f, "; "))
            end
        end
    end
    fx.Done()
end

local ids = {}
for id, from in pairs(seen) do ids[#ids + 1] = id .. "@" .. from end
table.sort(ids)
for id, from in pairs(REAL) do
    eq(seen[id], from, "the real " .. id .. " page was judged: " .. table.concat(ids, ", "))
end
eq(table.concat(EXEMPT.Unused(), ", "), "", "no stale exemption entry")
eq(table.concat(STAND_INS.Unused(), ", "), "", "no stale stand-in entry")
eq(table.concat(RHYTHM.Unused(), ", "), "", "no stale rhythm entry")

do
    local stale = W.Allow({ { "layout", "seeded: this page passes the grid" } })
    local Build = setfenv(assert(loadfile(".tools/tests/layout_fixture.lua")), getfenv(1))()
    local fx = Build({ atlases = "all" })
    local function Rhythm() return W.Allow({ { "progress: no gaps", "the fixture's three stat cells sit side by side" } }) end
    local f = G.Judge("layout", fx.page, fx.ns.UI, stale, Rhythm())
    eq(table.concat(f, "; "), "stale exemption layout", "an exempt page that passes fails as stale")
    local unlisted = G.Judge("layout", fx.page, fx.ns.UI, W.Allow({}), Rhythm())
    eq(#unlisted, 0, "a gridded page passes without an entry")
    fx.Done()
    local rf = setfenv(assert(loadfile(".tools/tests/route_page_fixture.lua")), getfenv(1))()({})
    ok(rf.hubFx.Open(rf.hubFx.Other()), "the stand-in page opens")
    local page = Page(rf.ns.Hub.Frame())
    local found = table.concat(G.Judge("other", page, rf.ns.UI, W.Allow({}), W.Allow({})), "; ")
    ok(found:find("no grid panels", 1, true) ~= nil, "seeded: a page neither gridded nor exempt fails: " .. found)
    rf.Done()
end
