local S = setfenv(assert(loadfile(".tools/tests/repfinder_setup.lua")), getfenv(1))()()
local R = S.R

ns.Data.Books = {
    continents = {}, zones = {}, list = {},
    milestones = { { books = 10, quest = 1, name = "A" }, { books = 20, quest = 2, name = "B" }, { books = 35, quest = 3, name = "C" } },
}
local arrow
local message
ns.RouteState = { legs = {} }
ns.RouteWaypoints = { ArrowLeg = function() return arrow end }
ns.RouteMix = { LastMessage = function() return message end }
addon("Features/TurnInRoute/RouteProgress.lua")
local RP, St = ns.RoutePlanner, ns.RouteState

eq(RP.Progress(), nil, "no legs, no progress")
local cell = RP.HubCell()
eq(cell.title, "Route stop"); eq(cell.value, "No route"); eq(cell.valueColor, "grey"); eq(cell.section, "route"); eq(cell.cur, nil)
eq(cell.detail2, "Plan one on Route"); eq(cell.tip, nil)
message = "Nothing new to add to the route. 3 quests have no known location."
local nr = RP.HubCell()
eq(nr.detail2, "Plan one on Route", "the cell keeps a short line"); eq(nr.tip, message, "the full message goes in the tooltip")
St.legs[1] = { number = 1, done = true, stop = { name = "A" }, steps = { { kind = "flight" } }, time = 60 }
St.legs[2] = { number = 2, stop = { name = "Bo" }, steps = { { kind = "flight" }, { kind = "boat", passed = true }, { kind = "hearth" } }, time = 120 }
St.legs[3] = { number = 3, stop = { name = "C" }, steps = { { kind = "boat" } }, time = 300 }
local p = RP.Progress()
eq(p.done, 1); eq(p.total, 3); eq(p.left, 2); eq(p.seconds, 420); eq(p.flights, 1); eq(p.boats, 1); eq(p.current, St.legs[2])
cell = RP.HubCell()
eq(cell.value, "2 of 3"); eq(cell.cur, 1); eq(cell.max, 3); eq(cell.detail, "7 min left"); eq(cell.detail2, "Next: Bo")
arrow = St.legs[3]; eq(RP.Progress().current, St.legs[3]); eq(RP.HubCell().value, "3 of 3")
arrow = St.legs[1]; eq(RP.Progress().current, St.legs[2], "a done leg under the arrow is not current")
St.legs[3].time = nil; eq(RP.Progress().seconds, nil); eq(RP.HubCell().detail, "2 stops left")
for _, leg in ipairs(St.legs) do leg.done = true end
eq(RP.Progress().current, nil, "every stop done: no current leg")
eq(RP.HubCell().value, "No route", "no current leg falls back to the no-route state")
for i = 1, 3 do St.legs[i] = nil end
for n = 3, 5 do St.legs[#St.legs + 1] = { number = n, stop = { name = "L" .. n }, steps = {}, time = 600 } end
arrow = nil
local restored = RP.HubCell()
eq(restored.value, "3 of 5", "restored legs numbered 3 to 5 keep their numbers")
arrow = St.legs[3]; eq(RP.HubCell().value, "5 of 5")
arrow = nil
local function Minutes(m) for _, l in ipairs(St.legs) do l.time = m * 60 end St.legs[2].time, St.legs[3].time = 0, 0; St.legs[1].time = m * 60; return RP.HubCell().detail end
eq(Minutes(59), "59 min left"); eq(Minutes(60), "1h 00m left"); eq(Minutes(65), "1h 05m left"); eq(Minutes(125), "2h 05m left")
for i = 1, 3 do St.legs[i] = nil end
St.legs[1] = { number = 1, stop = { name = "Bo" }, steps = {} }
St.legs[2] = { number = 2, stop = { name = "C" }, steps = {} }

local a = { faction = { id = 1 }, available = 5 }
local b = { faction = { id = 2 }, available = 2 }
local c = { faction = { id = 3 }, available = 0 }
R.window = { IsShown = function() return false end, Render = function() end, model = { loading = false, available = 7, factions = { a, b, c }, byId = { [576] = {} } } }
ns.CharData("repFinder").favourites = { 576 }
local rc = R.HubCell()
eq(rc.title, "To pick up"); eq(rc.value, "7 quests"); eq(rc.detail, "in 2 factions"); eq(rc.detail2, "1 starred"); eq(rc.section, "reputation")
ns.CharData("repFinder").favourites = { 576, 4242 }
eq(R.HubCell().detail2, "1 starred", "an id the model lacks is not counted")
ns.CharData("repFinder").favourites = { 576 }
for _, case in ipairs({ { "loading", true }, { "questsUnavailable", "No Questie" } }) do
    R.window.model[case[1]] = case[2]
    eq(R.HubCell().value, "-", case[1] .. " is not a real model")
    eq(R.HubFactions(12), nil, case[1] .. ": no faction list")
    R.window.model.loading, R.window.model.questsUnavailable = false, nil
end
R.notice = "Questie missing"
eq(R.HubCell().value, "-", "a notice is not a real model"); eq(R.HubFactions(12), nil)
R.notice = nil
R.window.model.available = 12345; eq(R.HubCell().value, "12,345 quests")
R.window.model.available = 1; b.available = 0; ns.CharData("repFinder").favourites = {}
local one = R.HubCell()
eq(one.value, "1 quest"); eq(one.detail, "in 1 faction"); eq(one.detail2, nil)
R.outdated = true
rc = R.HubCell()
eq(rc.value, "1 quest", "an outdated model keeps its cell until the rebuild lands")
R.outdated = false
local saved = R.window.model
R.window.model = nil
rc = R.HubCell()
eq(rc.value, "-"); eq(rc.valueColor, "grey"); eq(rc.detail, "Open Reputation"); eq(rc.detail2, "to count them")
R.window.model = saved

local progress
for _, f in ipairs({ "Logic", "Route", "UI/Page", "Books" }) do addon("Features/Books/" .. f .. ".lua") end
local B = ns.Books
B.Progress = function() return progress end
progress = { total = 40, handedIn = 31, found = 2, toHandIn = 2, next = { books = 35, name = "Scholar", need = 4 } }
local bc = B.HubCell()
eq(bc.title, "Books"); eq(bc.value, "31 / 40"); eq(bc.cur, 31); eq(bc.max, 40); eq(bc.detail, "4 to next reward"); eq(bc.detail2, "2 found")
eq(bc.section, "books")
eq(#bc.ticks, #ns.Data.Books.milestones); eq(bc.ticks[1], ns.Data.Books.milestones[1].books / 40)
eq(bc.tip, "Next reward: Scholar")
progress.next = { books = 35, name = "Scholar", need = 0, ready = true, level = 35 }; eq(B.HubCell().detail, "Reward: level 35")
eq(B.HubCell().tip, "Next reward: Scholar")
progress.next.level = nil; eq(B.HubCell().detail, "Reward ready")
progress.next, progress.found = nil, 0; eq(B.HubCell().detail, "Rewards complete"); eq(B.HubCell().detail2, nil); eq(B.HubCell().tip, nil)
progress = nil; eq(B.HubCell(), nil)
do
    local state = ns.features.Books.hub.helper.state
    progress = { total = 40, handedIn = 31, found = 2, remaining = 7, toHandIn = 2 }; eq(state(), "7 to find", "the books still to find, as the mock")
    progress.remaining = 0; eq(state(), "Every book is found.")
    progress.found, progress.handedIn = 0, 40; eq(state(), "Every book is handed in.")
    progress = nil; eq(state(), nil)
end
progress = { total = 40, handedIn = 31, found = 2, toHandIn = 2, next = { books = 35, name = "Scholar", need = 4 } }

St.legs[1].done = false
for _, c2 in ipairs({ RP.HubCell(), rc, B.HubCell() }) do ok(ns.HubContract.Cell(c2), "every cell passes Contract.Cell") end
do
    S.env.realWidths = true
    local probe = ns.UI.StatCell(UIParent, { width = 118, height = 106 })
    local function Fits(cell2, what)
        probe:SetCell(cell2)
        for _, k in ipairs({ "label", "value", "line1", "line2" }) do
            ok(not ns.UI.IsCut(probe[k]), what .. ": " .. k .. " fits 98 px at real widths: " .. tostring(probe[k]:GetText()))
        end
    end
    local seeded = probe.line2
    probe:SetCell({ title = "Books", value = "1", detail2 = "2 found, not handed in" })
    ok(ns.UI.IsCut(seeded), "seeded: the old Books line 2 is cut at real widths")
    local long = "Greater Friend of the Library"
    local books = {
        { need = 25 }, { need = 0, ready = true, level = 35 }, { need = 0, ready = true }, false,
    }
    for i, n in ipairs(books) do
        progress = { total = 40, handedIn = 40, found = 40, toHandIn = 2, next = n and { books = 35, name = long, need = n.need, ready = n.ready, level = n.level } or nil }
        Fits(B.HubCell(), "Books " .. i)
    end
    message = "Nothing new to add to the route. 12 quests have no known location."
    local legs = St.legs
    St.legs = {}
    Fits(RP.HubCell(), "Route, no route")
    for _, m in ipairs({ 5, 725 }) do
        St.legs = {}
        for n = 1, 25 do St.legs[n] = { number = n, stop = { name = "Salfa" }, steps = {}, time = m * 60 } end
        Fits(RP.HubCell(), "Route, " .. m .. " min")
    end
    St.legs = legs
    R.window.model.available = 999; Fits(R.HubCell(), "Rep Finder, 999")
    R.outdated = true; Fits(R.HubCell(), "Rep Finder, outdated"); R.outdated = false
    probe:Hide()
    S.env.realWidths = nil
end
ok(ns.features.RepFinder.hub.progress == R.HubCell, "the Rep Finder registers its cell")
ok(ns.features.Books.hub.progress == B.HubCell, "Books registers its cell")
S.Restore()
