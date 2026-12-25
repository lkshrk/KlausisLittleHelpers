addon("Features/TurnInRoute/RouteSources.lua")
addon("Features/TurnInRoute/RouteRows.lua")
local RR = ns.RouteRows
eq(RR.View({}, {}).message.text, "Nothing to turn in.", "an empty view says the default empty text")
local sw = { name = "Stormwind" }
eq(RR.StepText({ kind = "flight", from = { name = "Ironforge" }, to = sw }), "Fly Ironforge to Stormwind")
eq(RR.StepText({ kind = "entrance", from = { name = "Dire Maul entrance" }, to = sw }), "Enter via Dire Maul entrance")
eq(RR.StepText({ kind = "ground", from = sw, to = sw }), nil)
eq(RR.StepIcon({ kind = "boat", from = sw, to = sw }).atlas, "flightmasterferry")
eq(RR.StepIcon({ kind = "teleport", from = sw, to = sw }), nil, "teleport without a spell is text-only")
eq(RR.StepIcon({ kind = "entrance", from = { raid = true }, to = sw }).atlas, "raid")
eq(RR.Count(1), "1 stop left"); eq(RR.Count(5), "5 stops left")
eq(RR.ZoneInline(150, 74), true); eq(RR.ZoneInline(150, 75), false)
eq(RR.BlockHeight(2, false, 1, 0), 4 + 36 + 18 + 14 + 4)
eq(RR.BlockHeight(0, true, 2, 28), 4 + 18 + 14 + 28 + 2 + 28 + 4)
eq(select(1, RR.WindowHeight(100, 1000)), 172); eq(select(2, RR.WindowHeight(100, 1000)), false)
local h, s = RR.WindowHeight(900, 1000); eq(h, 600); eq(s, true)
eq(RR.ScrollTo(300, 380, 0, 200), 180); eq(RR.ScrollTo(20, 60, 100, 200), 20); eq(RR.ScrollTo(50, 90, 0, 200), 0)

local function Leg(n, steps, extra)
    local stop = { name = "NPC" .. n, zone = "Zone", quests = { "Q" .. n }, questIds = { n }, levels = { 10 } }
    for k, v in pairs(extra or {}) do stop[k] = v end
    return { number = n, stop = stop, steps = steps or {}, transit = {} }
end
local fly = { kind = "flight", from = sw, to = sw }
local enter = { kind = "entrance", from = { name = "Door" }, to = sw, passed = true }
local a, b = Leg(1, { enter, fly }, { hint = "Needs the Crescent Key." }), Leg(3, {}, { pickup = true })
local tomtom = { label = "TomTom", arrow = true, arrowName = "TomTom" }
local v = RR.View({ a, b }, { guidance = tomtom })
eq(v.guidance, tomtom, "the view carries the guidance")
eq(v.state, "active"); eq(v.count, "2 stops left"); eq(#v.blocks, 2); eq(v.blocks[1].current, true)
eq(v.blocks[1].steps[1].passed, true); eq(v.blocks[1].steps[2].mark, true, "> on the first unpassed step")
eq(v.blocks[1].stop.mark, nil); eq(v.blocks[1].hint, "Needs the Crescent Key.")
eq(v.blocks[2].hint, nil, "hint only on the arrow's leg"); eq(v.blocks[2].stop.number, 3, "numbers keep gaps")
eq(v.blocks[2].stop.pickup, nil, "a block carries no pickup flag")
fly.passed = true
v = RR.View({ a, b }, {})
eq(v.blocks[1].stop.mark, true, "> moves to the stop when every step is passed")
local marks = 0
for _, blk in ipairs(v.blocks) do
    if blk.stop.mark then marks = marks + 1 end
    for _, st in ipairs(blk.steps) do if st.mark then marks = marks + 1 end end
end
eq(marks, 1, "exactly one mark")
v = RR.View({ a, b }, { arrowLeg = b })
eq(v.blocks[2].current, true); eq(v.blocks[2].stop.mark, true, "a leg without shown steps marks its stop")
eq(v.blocks[1].hint, nil)
a.done = true
eq(RR.View({ a, b }, { arrowLeg = a }).blocks[1].leg, b, "a done arrow leg falls back to the first open leg")
b.done = true
v = RR.View({ a, b }, { finished = true, kind = "pickup" })
eq(v.state, "finished"); eq(v.count, nil); eq(v.stopTip, nil); eq(v.message.title, "Route complete.")
eq(v.message.text, "Refresh routes your next turn-ins.", "a pickup kind reads as turn-ins"); eq(v.refreshTip, "Route your turn-ins again.")
eq(RR.View({}, { kind = "pickup" }).message.text, "Nothing to turn in.")
eq(RR.View({}, {}).message.text, "Nothing to turn in.")
v = RR.View({ Leg(2) }, { paused = true })
eq(v.banner, "Paused until you leave the instance")
local tip = RR.Tooltip(Leg(4, {}, { pickup = true, hint = "Inside." }), { guidance = tomtom, paused = false })
eq(tip[1].left, "4. NPC4"); eq(tip[2].grey, true); eq(tip[3].left, "Turn in: Q4", "no Pick up rows"); eq(tip[5].left, "Inside.")
eq(tip[7].left, "Click: point the TomTom arrow here."); eq(tip[8].left, "Right-click: skip this stop."); eq(tip[8].green, true)
tip = RR.Tooltip(Leg(6), { guidance = { label = "Shortest Path", arrow = true, arrowName = "Shortest Path" } })
eq(tip[#tip - 1].left, "Click: point the Shortest Path arrow here.", "the arrow names its provider")
tip = RR.Tooltip(Leg(6), { guidance = { label = "EllesmereUI arrow", arrow = true, arrowName = "EllesmereUI" } })
eq(tip[#tip - 1].left, "Click: point the EllesmereUI arrow here.", "the hint uses the provider's arrow name")
tip = RR.Tooltip(Leg(6), { guidance = { label = "Game waypoint", arrow = false } })
eq(tip[#tip - 1].left, "Click: set the map waypoint here.", "without an arrow the click sets the map waypoint")
tip = RR.Tooltip(Leg(6), {})
eq(tip[#tip].left, "Right-click: skip this stop."); eq(tip[#tip - 1].left, " ", "no Click line without a provider")
tip = RR.Tooltip(Leg(5), { guidance = tomtom, paused = true })
eq(tip[3].left, "Turn in: Q5"); eq(tip[#tip].left, "Right-click: skip this stop."); eq(tip[#tip - 1].left, " ", "no Click line while paused")
local fallback = Leg(9, { { kind = "ground" } }, { quests = {}, levels = false })
v = RR.View({ fallback }, {})
eq(v.blocks[1].quests[1].title, "Quest 9")
eq(v.blocks[1].quests[1].level, false)
eq(#v.blocks[1].steps, 0)
eq(v.blocks[1].stop.mark, true)
eq(RR.Tooltip(fallback, {})[3].left, "Turn in: Quest 9")
eq(RR.ScrollTo(100, 400, 150, 200), 100, "oversized block aligns its top")
eq(RR.StepIcon({ kind = "teleport", spellID = 123 }).spell, 123)
eq(RR.StepIcon({ kind = "hearth" }).item, 6948)
eq(RR.StepIcon({ kind = "flight" }).atlas, "flightmaster")
eq(RR.StepIcon({ kind = "entrance", from = {} }).atlas, "dungeon")

local bookWords = { verb = "Pick up", refreshTip = "Route the books you still need again.",
    finishedText = "Refresh routes the books you still need.", empty = "Every book is found." }
v = RR.View({ Leg(1) }, {})
eq(v.refreshTip, "Route your turn-ins again.", "default refresh tooltip")
v = RR.View({}, { finished = true })
eq(v.message.text, "Refresh routes your next turn-ins.", "default finished text")
v = RR.View({}, {})
eq(v.message.text, "Nothing to turn in.", "default empty text")
eq(RR.Tooltip(Leg(7), {})[3].left, "Turn in: Q7")
v = RR.View({}, { words = bookWords })
eq(v.message.text, "Every book is found.")
eq(v.refreshTip, "Route the books you still need again.")
v = RR.View({}, { words = bookWords, finished = true })
eq(v.message.text, "Refresh routes the books you still need.")
v = RR.View({ Leg(2) }, { words = { verb = "Pick up" } })
eq(v.refreshTip, "Route your turn-ins again.", "unset words keep their defaults")
eq(v.words.verb, "Pick up")
eq(RR.Tooltip(Leg(7), { words = bookWords })[3].left, "Pick up: Q7")

local Src = ns.RouteSources
local d = Src.Words(nil)
eq(d.verb, "Turn in"); eq(d.windowTitle, "Quest Route"); eq(d.noun[2], "turn-ins"); eq(d.empty, "Nothing to turn in.")
eq(d.stopIcon, "questActive", "a route stop shows the quest icon by default")
eq(RR.View({ Leg(2) }, {}).blocks[1].stop.icon, "questActive", "a view without words draws the quest icon")
eq(RR.View({ Leg(2) }, { words = { stopIcon = "loreBook" } }).blocks[1].stop.icon, "loreBook", "a source's stop icon reaches the view")
Src.Register("wordy", { title = "W", noun = { "book", "books" }, verb = "Pick up" })
local w, source = Src.Words({ "wordy" })
eq(w.verb, "Pick up"); eq(w.noun[1], "book"); eq(w.windowTitle, "Quest Route", "a missing word falls back")
Src.Register("iconic", { title = "I", stopIcon = "loreBook" })
eq(Src.Words({ "iconic" }).stopIcon, "loreBook", "a source declares its stop icon")
eq(source.key, "wordy"); eq(source.title, "W"); eq(source.order, 0); eq(source.questLog, nil, "sources keep no questLog flag")
eq(select(2, Src.Words({ "wordy", "other" })), nil, "several sources use the defaults")
eq(Src.Words({ "wordy", "other" }).verb, "Turn in")

do
    local leg = Leg(3, {}, { quests = { "Q1", "Q2" }, questIds = { 1, 2 }, sourceKeys = { "books-all", "quests" }, levels = false })
    local sources = { ["books-all"] = { verb = "Pick up", stopIcon = "loreBook" } }
    local ctx = { sourceOf = function(key) return sources[key] end, words = { verb = "Turn in", stopIcon = "questActive" } }
    local lines = RR.Tooltip(leg, { words = ctx.words, sourceOf = ctx.sourceOf })
    eq(lines[3].left, "Pick up: Q1", "per quest verb"); eq(lines[4].left, "Turn in: Q2")
    eq(RR.View({ leg }, ctx).sourceOf, ctx.sourceOf)
    eq(RR.View({ leg }, ctx).blocks[1].stop.icon, "loreBook", "first quest's source icon")
    sources["books-all"] = { verb = "Pick up" }
    eq(RR.View({ leg }, ctx).blocks[1].stop.icon, "questActive", "falls back to words")
end

do
    local l1, l2, l3 = Leg(1), Leg(2), Leg(3)
    local sv = RR.View({ l1, l2, l3 }, { arrowLeg = l2, strip = true })
    sv.stripStops = 1
    local only = RR.Strip(sv)
    eq(#only, 1, "one stop: the current leg only"); eq(only[1].leg, l2); eq(only[1].current, true)
    sv.stripStops = nil
    local def = RR.Strip(sv)
    eq(#def, 2, "default: current and what follows, no finished stop yet"); eq(def[2].leg, l3); eq(def[2].compact, true)
    eq(#def[2].steps, 0, "a following stop is one line"); eq(def[2].current, nil)
    local d1, c2, n3, n4, n5 = Leg(1), Leg(2), Leg(3), Leg(4), Leg(5)
    d1.done = true
    local full = RR.View({ d1, c2, n3, n4, n5 }, { strip = true })
    local four = RR.Strip(full)
    eq(#four, 4, "default 4: last, current, next two")
    eq(four[1].leg, d1); eq(four[1].done, true); eq(four[2].leg, c2); eq(four[2].current, true); eq(four[3].leg, n3); eq(four[4].leg, n4)
    full.stripStops = 2
    local two = RR.Strip(full)
    eq(#two, 2, "2: current and next, no finished stop"); eq(two[1].leg, c2); eq(two[2].leg, n3)
    full.stripStops = 3
    eq(RR.Strip(full)[1].leg, d1, "from 3 up the last finished stop leads")
    full.stripStops = 99
    eq(#RR.Strip(full), 5, "capped by the stops there are")
    eq(RR.View({ d1, c2 }, {}).lastDone, nil, "the full view has no lastDone")
    eq(RR.View({ d1, c2 }, { strip = true, stripStops = 6 }).stripStops, 6)
    eq(sv.strip, true); eq(#sv.blocks, 3, "the view keeps every leg for the planner's readers")
    eq(sv.count, "3 stops left")
    eq(RR.View({ l1, l2, l3 }, { arrowLeg = l2, strip = true, leftOut = 2 }).count, "3 stops left - 2 left out")
    eq(RR.View({ l1, l2, l3 }, { arrowLeg = l2, leftOut = 2 }).count, "3 stops left", "the full view keeps its count")
    eq(#RR.View({ l1, l2, l3 }, { arrowLeg = l2 }).blocks, 3)
    eq(RR.Strip(RR.View({ l1, l2, l3 }, { strip = true }))[1].leg, l1, "no arrow: the first leg")
    eq(RR.View({ l1 }, { strip = true, guidance = tomtom }).guidance, tomtom)
end

local mixed = ns.RouteSources.Words({ "a", "b" })
eq(mixed.noun[1], "stop"); eq(mixed.noun[2], "stops", "a mixed route counts stops"); eq(mixed.refreshTip, "Route your stops again.")
eq(mixed.verb, "Turn in", "the other words stay default")
eq(RR.ActionTip("Refresh", "text")[1].gold, true); eq(RR.ActionTip("Refresh", "text")[2].grey, true)

do
    local l1, l2, l3 = Leg(1), Leg(2), Leg(3)
    l1.done = true
    local view = RR.View({ l1, l2, l3 }, {})
    eq(#view.blocks, 2); eq(#view.doneBlocks, 1); eq(view.doneBlocks[1].stop.number, 1); eq(view.doneBlocks[1].done, true)
    eq(view.doneBlocks[1].stop.name, "NPC1"); eq(view.doneBlocks[1].leg, l1)
    eq(RR.View({ l1, l2, l3 }, { strip = true }).doneBlocks, nil, "the strip view has no done blocks")
    local pick = { verb = "Pick up", stopIcon = "questAvailable" }
    local mixedLeg = Leg(4, {}, { sourceKeys = { "repgivers", false } })
    mixedLeg.stop.questIds, mixedLeg.stop.quests = { 4, 5 }, { "Q4", "Q5" }
    mixedLeg.stop.sourceKeys = { "repgivers", nil }
    view = RR.View({ mixedLeg }, { sourceOf = function(key) return key == "repgivers" and pick or nil end })
    local quests = view.blocks[1].quests
    eq(quests[1].verb, "Pick up"); eq(quests[1].icon, "questAvailable")
    eq(quests[2].verb, "Turn in"); eq(quests[2].icon, "questActive")
end
