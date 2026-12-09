addon("Core/Reputation.lua")
ns.UI = ns.UI or {}
ns.UI.FormatNumber = function(n)
    local s = tostring(math.floor(n + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
ns.UI.HexCode = function(r, g, b)
    return ("%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
addon("Features/FarmTracker/FarmTrackerLogic.lua")
addon("Features/RepTracker/RepTrackerLogic.lua")
addon("Core/QuestItemCounts.lua"); addon("Features/RepTracker/RepTrackerTurnIns.lua")
addon("Features/RepTracker/RepTrackerLines.lua")
local V, T = ns.RepTrackerLines.View, ns.RepTrackerTurnIns
_G.ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" }, [2] = { hex = "|cff1eff00" } }

local turnIns = T.Build({
    { id = 8466, rep = 50, items = { 21377 } },
    { id = 8469, rep = 50, items = { 21383 } },
}, { [8466] = { [21377] = 5 }, [8469] = { [21383] = 5 } }, {}, {})

local function line(view, label)
    for _, l in ipairs(view.summary) do if l.label == label .. ":" then return l end end
end

local function sub(view, parent, label)
    local inside = false
    for _, l in ipairs(view.summary) do
        if l.label == parent .. ":" then inside = true
        elseif not l.indent then inside = false
        elseif inside and l.label == label then return l end
    end
end

local function model(over)
    local data = { currentStanding = 9000 + 3200, nextReactionThreshold = 21000, currentReactionThreshold = 9000, reaction = 6 }
    local held = { [21377] = 10, [21383] = 5 }
    local value, sAfter, left, perItem = T.Value(turnIns, held, data.currentStanding, nil)
    local m = {
        name = "Timbermaw Hold", data = data, elapsed = 2530, allElapsed = 7200, gain = 1295, allGain = 5000,
        recentRate = 1850, sessionRate = 1700, allRate = 1500, itemRate = 2000, value = value, valueToNext = value,
        sAfter = sAfter, perItem = perItem, left = left, turnIns = turnIns, held = held, looted = { [21377] = 12, [21383] = 3 },
        allLooted = { [21377] = 47, [21383] = 9 }, killCap = 21000, bankState = "fresh", bankAge = nil, hasTurnIns = true,
        also = {}, itemNames = { [21377] = { name = "Deadwood Headdress Feather", quality = 1 },
            [21383] = { name = "Winterfall Spirit Beads", quality = 2 } },
    }
    for k, v in pairs(over or {}) do m[k] = v end
    for _, k in ipairs((over or {}).clear or {}) do m[k] = nil end
    return m
end

local function hex(reaction) return "|cff" .. ns.UI.HexCode(ns.Reputation.Color(reaction)) end

local v = V(model())
eq(line(v, "Standing").value, hex(6) .. "Honored|r 3,200/12,000", "the standing name in its standing colour, numbers white")
eq(line(v, "Standing").color, nil)
eq(line(v, "Elapsed").value, "00:42:10 (02:00:00)", "session (all time)")
eq(line(v, "Elapsed").reserve, "00:00:00 (00:00:00)")
eq(line(v, "Elapsed").tooltip[2][1], "This session: 00:42:10"); eq(line(v, "Elapsed").tooltip[3][1], "All time: 02:00:00")
eq(line(v, "Gained").value, "1,295 (5,000)")
eq(line(v, "Gained").tooltip[1][1], "Gained"); eq(line(v, "Gained").tooltip[1][2], "gold"); eq(line(v, "Gained").tooltip[3][1], "All time: 5,000")
local first = V(model({ allElapsed = 2530, allGain = 1295 }))
eq(line(first, "Elapsed").value, "00:42:10", "no brackets while equal"); eq(line(first, "Gained").value, "1,295")
eq(line(first, "Gained").tooltip[3][1], "All time: 1,295", "the all-time value stays in the tooltip")
eq(line(v, "Rep/hour").value, "1,850")
eq(line(v, "Rep/hour").tooltip[1][1], "Reputation per hour"); eq(line(v, "Rep/hour").tooltip[1][2], "gold")
eq(line(v, "Rep/hour").tooltip[2][1], "Last 10 minutes, without hand-ins: 1,850")
eq(line(v, "Rep/hour").tooltip[3][1], "Session: 1,700")
eq(line(v, "Rep/hour").tooltip[4][1], "All time: 1,500")
eq(line(v, "Rep/hour").tooltip[5][1], "With looted items: 2,000")
eq(line(v, "Rep/hour").tooltip[6][1], "Session and all time count hand-ins too."); eq(line(v, "Rep/hour").tooltip[6][2], "grey")
eq(line(v, "Held items").value, "+150 rep")
eq(line(v, "Items value"), nil); eq(line(v, "Next"), nil); eq(line(v, "Exalted"), nil)
eq(line(v, "To Revered").value, "4h 46m")
eq(line(v, "To Exalted").value, "16h 07m")
local function labels(view)
    local out = {}
    for i, l in ipairs(view.summary) do out[i] = l.label end
    return table.concat(out, " ")
end
eq(labels(v), "Standing: Elapsed: Gained: Rep/hour: Held items: To Revered: with turn-ins items To Exalted: with turn-ins items",
    "with items and turn-ins as sub-rows of each To line")
local withNext, withExalted = sub(v, "To Revered", "with turn-ins"), sub(v, "To Exalted", "with turn-ins")
eq(withNext.value, "4h 41m"); eq(withExalted.value, "16h 02m")
eq(withNext.color, "green", "the faster time in green"); eq(line(v, "To Revered").color, nil, "the parent stays white")
eq(withNext.indent, true); eq(withNext.labelColor, "grey", "a grey sub-row label")
eq(withNext.tooltip[1][1], "With turn-ins"); eq(withNext.tooltip[1][2], "gold")
eq(withNext.tooltip[2][1], "4h 41m"); eq(withNext.tooltip[2][2], "white")
eq(withNext.tooltip[3][1], "Counts the rep your held items give when turned in."); eq(withNext.tooltip[3][2], "grey")
eq(withExalted.tooltip[2][1], "16h 02m")
local sameMinute = V(model({ valueToNext = 1, value = 1 }))
eq(line(sameMinute, "To Revered").value, "4h 46m", "with items is left out when it formats the same")
eq(sub(sameMinute, "To Revered", "with turn-ins"), nil, "no with-items row when it formats the same")
ok(line(v, "Rep/hour").color ~= "grey", "a rate is white")
eq(line(V(model({ recentMinutes = 15 })), "Rep/hour").tooltip[2][1], "Last 15 minutes, without hand-ins: 1,850")
eq(v.bar.cur, 3200); eq(v.bar.max, 12000); eq(v.bar.projected, 3200 + 150); eq(v.bar.standingText, "Honored 3,200/12,000")
eq(#v.rows, 2)
eq(table.concat(v.header, "|"), "Looted|Held|Need|Rep", "a column header over the rows")
eq(v.rows[1].name, "|cffffffffDeadwood Headdress Feather|r")
eq(table.concat(v.rows[1].cells, "|"), "12|10|865|+100")
eq(v.rows[1].colors[4], "green")
eq(v.rows[1].itemID, 21377)
eq(v.rows[1].tooltip[1][1], "12 looted this session")
eq(v.rows[1].tooltip[2][1], "47 looted all time")
eq(v.rows[1].tooltip[3][1], "10 in your bags and bank")
eq(v.rows[1].tooltip[4][1], "+100 Timbermaw Hold when turned in"); eq(v.rows[1].tooltip[4][2], "white")
eq(v.hint, nil)
ok(not table.concat(v.rows[2].cells):find("*", 1, true), "fresh bank has no mark")

local handIn = sub(v, "To Revered", "items")
eq(handIn.value, "15 / 880", "8,800 to Revered is 880 feathers; the 150 rep held is worth 15")
eq(handIn.tooltip[1][1], "Items to Revered"); eq(handIn.tooltip[1][2], "gold")
eq(handIn.tooltip[2][1], "865 more Deadwood Headdress Feather"); eq(handIn.tooltip[2][2], "white")
eq(handIn.tooltip[3][1], "173 x 5 Deadwood Headdress Feather (+50 each)"); eq(handIn.tooltip[3][2], "white")
eq(handIn.tooltip[4][1], "173 x 5 Winterfall Spirit Beads (+50 each)")
eq(handIn.tooltip[5][1], "Held counts all items in your bags and bank, as Deadwood Headdress Feather."); eq(handIn.tooltip[5][2], "grey")
eq(handIn.indent, true); eq(handIn.labelColor, "grey", "a grey sub-row like with items")
local toExalted = sub(v, "To Exalted", "items")
eq(toExalted.value, "15 / 2,980", "29,800 to Exalted is 2,980 feathers")
eq(toExalted.tooltip[1][1], "Items to Exalted"); eq(toExalted.tooltip[2][1], "2,965 more Deadwood Headdress Feather")

local short = V(model({ data = { currentStanding = 9000 + 3200, nextReactionThreshold = 21000, currentReactionThreshold = 9000, reaction = 6 },
    held = { [21377] = 0 }, value = 0, valueToNext = 0, perItem = {}, sAfter = 12200 }))
eq(sub(short, "To Revered", "items").value, "0 / 880")
eq(line(short, "Held items").value, "+0 rep")
eq(line(short, "To Revered").value, "4h 46m")

local sooner = V(model({ valueToNext = 8800 }))
eq(line(sooner, "To Revered").value, "now with turn-ins")
eq(sooner.summary[7].label, "To Exalted:", "now with turn-ins needs no sub-rows")
eq(sub(sooner, "To Revered", "items"), nil, "nothing to hand in once the held items reach it")
eq(sooner.rows[1].cells[3], "-", "no need once the held items reach the next standing"); eq(sooner.rows[1].colors[3], "grey")

local farm = { looted = { [21377] = 20 }, elapsed = 3600 }
local function with(over)
    local out = {}
    for k, x in pairs(farm) do out[k] = x end
    for k, x in pairs(over) do out[k] = x end
    return out
end
local revered = { currentStanding = 25000, nextReactionThreshold = 42000, currentReactionThreshold = 21000, reaction = 7 }
local capped = V(model(with({ data = revered, value = 0, valueToNext = 0, perItem = {}, sAfter = 25000 })))
eq(line(capped, "To Exalted").value, "85h 00m items only", "past the kill cap: 17,000 rep at 200 an hour from 20 feathers")
eq(#capped.summary, 7, "Revered: one To Exalted line")
local noItemRate = V(model({ data = revered, value = 0, valueToNext = 0, perItem = {}, sAfter = 25000, looted = {} }))
eq(line(noItemRate, "To Exalted").value, "-", "past the kill cap the kill rate never stands in for the item rate")
eq(line(capped, "To Exalted").tooltip[1][1], "To Exalted"); eq(line(capped, "To Exalted").tooltip[1][2], "gold")
eq(line(capped, "To Exalted").tooltip[2][1], "85h 00m"); eq(line(capped, "To Exalted").tooltip[2][2], "white")
eq(line(capped, "To Exalted").tooltip[3][1], "From turn-in items looted this session: 200 rep/hour."); eq(line(capped, "To Exalted").tooltip[3][2], "grey")
eq(line(capped, "To Exalted").tooltip[4][1], "Kills stop giving reputation at Revered.")
eq(line(v, "To Revered").tooltip[1][1], "To Revered"); eq(line(v, "To Revered").tooltip[2][1], "4h 46m")
eq(line(v, "To Revered").tooltip[3][1], "From reputation gained in the last 10 minutes, hand-ins left out.")
eq(line(v, "To Revered").tooltip[3][2], "grey")

local noKills = V(model(with({ clear = { "recentRate", "sessionRate", "killCap" }, gain = 0, allGain = 0 })))
eq(line(noKills, "To Revered").value, "43h 15m items only", "no rep gained: 8,650 rep after the held items at 200 an hour")
eq(line(noKills, "To Exalted").value, "148h 15m items only")
eq(sub(noKills, "To Revered", "with turn-ins"), nil, "the items time already counts held items")
ok(sub(noKills, "To Revered", "items") ~= nil, "the items sub-row stays")
eq(line(noKills, "To Revered").tooltip[3][1], "From turn-in items looted this session: 200 rep/hour.")
eq(line(noKills, "To Revered").tooltip[4][1], "No reputation from kills in the last 10 minutes.")
local part = V(model(with({ clear = { "recentRate", "killCap" }, looted = { [21377] = 3 }, elapsed = 360 })))
eq(line(part, "To Revered").value, "28h 50m items only", "3 of 5 feathers count their share: 300 rep an hour")
eq(line(V(model(with({ clear = { "recentRate", "killCap" }, elapsed = 59 }))), "To Revered").value, "-", "under a minute gives no rate")
local stopped = V(model(with({ clear = { "recentRate", "killCap" } })))
eq(line(stopped, "To Revered").value, "43h 15m items only", "kills stopped giving rep: the item time takes over")
local covered = V(model(with({ clear = { "recentRate", "killCap" }, valueToNext = 8800 })))
eq(line(covered, "To Revered").value, "now with turn-ins", "held items covering the gap win over the item time")
eq(line(covered, "To Revered").color, "green")
local nothing = V(model({ clear = { "recentRate", "killCap" }, looted = {} }))
eq(line(nothing, "To Revered").value, "-", "no kill rate and no counted drops"); eq(line(nothing, "To Revered").tooltip, nil)
local lowCap = T.Build({ { id = 8466, rep = 50, items = { 21377 }, maxRep = 15000 } }, { [8466] = { [21377] = 5 } }, {}, {})
local capVal, capAfter, capLeft, capPer = T.Value(lowCap, { [21377] = 10 }, 12200, nil)
local stuck = V(model(with({ clear = { "recentRate", "killCap" }, turnIns = lowCap, value = capVal, valueToNext = capVal,
    sAfter = capAfter, left = capLeft, perItem = capPer })))
eq(line(stuck, "To Revered").value, "-", "turn-ins that stop below the standing never get there"); eq(line(stuck, "To Revered").color, "grey")
eq(line(stuck, "To Revered").tooltip[1][1], "To Revered"); eq(line(stuck, "To Revered").tooltip[2][1], "Turn-ins stop at Honored 6,000.")
eq(line(stuck, "To Revered").tooltip[2][2], "white")
eq(line(stuck, "To Exalted").value, "-")
eq(line(V(model({ turnIns = lowCap, value = capVal, valueToNext = capVal, sAfter = capAfter, left = capLeft, perItem = capPer, killCap = nil })),
    "To Revered").value, "4h 46m", "with a kill rate the capped turn-ins keep today's time")
local split = T.Build({ { id = 8466, rep = 50, items = { 21377 }, maxRep = 21000 }, { id = 8469, rep = 50, items = { 21383 } } },
    { [8466] = { [21377] = 5 }, [8469] = { [21383] = 5 } }, {}, {})
local spVal, spAfter, spLeft, spPer = T.Value(split, { [21377] = 10 }, 12200, nil)
local onlyCapped = V(model(with({ clear = { "recentRate", "killCap" }, turnIns = split, held = { [21377] = 10 }, value = spVal,
    valueToNext = spVal, sAfter = spAfter, left = spLeft, perItem = spPer })))
eq(line(onlyCapped, "To Revered").value, "43h 30m items only", "the looted feathers reach Revered")
eq(line(onlyCapped, "To Exalted").value, "-", "beads were never looted, so they carry nothing past the feathers' cap")
eq(line(onlyCapped, "To Exalted").tooltip[2][1], "Turn-ins stop at Revered.")
eq(line(capped, "Standing").value, hex(7) .. "Revered|r 4,000/21,000")

local exalted = V(model({ data = { currentStanding = 42000, nextReactionThreshold = 42000, currentReactionThreshold = 42000, reaction = 8 },
    value = 0, valueToNext = 0, perItem = {}, sAfter = 42000 }))
eq(line(exalted, "Standing").value, hex(8) .. "Exalted|r")
eq(line(exalted, "To Exalted"), nil); eq(exalted.bar, nil)
eq(sub(exalted, "To Revered", "items"), nil)
eq(exalted.rows[1].cells[4], "capped"); eq(exalted.rows[2].cells[4], "capped"); eq(exalted.rows[1].cells[3], "-")
eq(exalted.rows[1].tooltip[4][1], "No reputation at Exalted."); eq(exalted.rows[1].tooltip[4][2], "grey")

local fresh = V(model({ clear = { "recentRate", "sessionRate", "itemRate" }, gain = 0, allGain = 0, value = 0, valueToNext = 0,
    held = {}, looted = {}, perItem = {}, sAfter = 12200 }))
eq(line(fresh, "Rep/hour").value, "-"); eq(line(fresh, "Rep/hour").color, "grey")
eq(line(fresh, "To Revered").value, "-"); eq(line(fresh, "To Revered").color, "grey")
eq(line(fresh, "To Exalted").value, "-")
eq(#fresh.rows, 0); eq(fresh.header, nil, "no header without rows")

local also = V(model({ also = { { name = "Argent Dawn", gain = 25 }, { name = "Cenarion Circle", gain = 120 } } }))
eq(line(also, "Also").value, "+120 Cenarion Circle, +25 Argent Dawn")
local also3 = V(model({ also = { { name = "A", gain = 10 }, { name = "B", gain = 30 }, { name = "C", gain = 20 } } }))
eq(line(also3, "Also").value, "+30 B, +20 C and 1 more")
eq(line(also3, "Also").tooltip[1][1], "Also gained this session"); eq(line(also3, "Also").tooltip[1][2], "gold")
eq(#line(also3, "Also").tooltip, 4); eq(line(also3, "Also").tooltip[4][1], "+10 A"); eq(line(also3, "Also").tooltip[4][2], "white")
eq(line(v, "Also"), nil)

local unknown = V(model({ bankState = "unknown" }))
eq(unknown.hint.text, "Bank not seen: open your bank once")
eq(unknown.hint.tooltip[1][1], "Bank count unknown"); eq(unknown.hint.tooltip[1][2], "gold")
eq(unknown.hint.tooltip[2][1], "Held counts show your bags only. Open your bank to include it.")
eq(table.concat(unknown.rows[1].cells, "|"), "12|10*|865|+100")
local stale = V(model({ bankState = "stale", bankAge = "3 days ago" }))
eq(stale.hint.text, "Bank count from 3 days ago")
eq(stale.hint.tooltip[1][1], "Bank count from an earlier login")
eq(stale.hint.tooltip[2][1], "Items moved by mail or other characters since then are not counted. Open your bank to refresh.")
eq(table.concat(stale.rows[1].cells, "|"), "12|10*|865|+100")

local kill = V(model({ hasTurnIns = false, turnIns = {}, held = {}, looted = {}, bankState = "unknown", value = 0, valueToNext = 0, perItem = {} }))
eq(line(kill, "Held items"), nil); eq(sub(kill, "To Revered", "items"), nil)
eq(#kill.rows, 0); eq(kill.hint, nil)
eq(#line(kill, "Rep/hour").tooltip, 5, "no looted-items line without turn-ins"); eq(line(kill, "Rep/hour").tooltip[5][1], "Session and all time count hand-ins too.")
eq(line(kill, "To Revered").value, "4h 46m")

local noname = V(model({ itemNames = {}, looted = { [21377] = 1 }, held = {} }))
eq(noname.rows[1].name, "|cffffffffItem 21377|r")

local noBank = V(model({ bankState = nil }))
eq(noBank.hint, nil); eq(table.concat(noBank.rows[1].cells, "|"), "12|10|865|+100")
eq(V(model({ bankState = "bogus" })).hint, nil)

local gated = T.Build({ { id = 8364, rep = 150, items = { 20515 }, minRep = 21000 }, { id = 7899, rep = 100, items = { 5134 }, maxRep = 500 } },
    { [8364] = { [20515] = 3 }, [7899] = { [5134] = 5 } }, {}, {})
local gm = V(model({ turnIns = gated, held = { [20515] = 3, [5134] = 5 }, looted = { [20515] = 1, [5134] = 1 },
    allLooted = {}, itemNames = { [20515] = { name = "Rune", quality = 1 }, [5134] = { name = "Bits", quality = 1 } },
    value = 0, valueToNext = 0, perItem = {} }))
local byId = {}
for _, r in ipairs(gm.rows) do byId[r.itemID] = r end
eq(byId[20515].cells[4], "locked"); eq(byId[20515].tooltip[4][1], "Needs Revered."); eq(byId[20515].tooltip[4][2], "grey")
eq(byId[20515].cells[3], "-", "no need for a locked turn-in"); eq(byId[20515].colors[3], "grey")
eq(byId[5134].cells[4], "capped"); eq(byId[5134].tooltip[4][1], "No reputation at Honored.")

local ad = T.Build({
    { id = 5402, rep = 25, items = { 12840 } }, { id = 5403, rep = 25, items = { 12841 } }, { id = 5404, rep = 25, items = { 12843 } },
}, { [5402] = { [12840] = 20 }, [5403] = { [12841] = 10 }, [5404] = { [12843] = 1 } }, {}, {})
local adData = { currentStanding = 9000 + 10046, nextReactionThreshold = 21000, currentReactionThreshold = 9000, reaction = 6 }
local adHeld = { [12840] = 25, [12841] = 8, [12843] = 0 }
local adValue, adAfter, adLeft, adPer = T.Value(ad, adHeld, adData.currentStanding, nil)
eq(adValue, 25); eq(adLeft[12840], 5); eq(adLeft[12841], 8)
local adv = V(model({ name = "Argent Dawn", data = adData, turnIns = ad, held = adHeld, value = adValue, valueToNext = adValue,
    sAfter = adAfter, left = adLeft, perItem = adPer, looted = { [12840] = 6, [12841] = 3, [12843] = 1 }, allLooted = {}, killCap = nil,
    itemNames = { [12840] = { name = "Minion's Scourgestone", quality = 1 }, [12841] = { name = "Invader's Scourgestone", quality = 1 },
        [12843] = { name = "Corruptor's Scourgestone", quality = 1 } } }))
eq(line(adv, "Held items").value, "+25 rep")
eq(sub(adv, "To Revered", "items").value, "25 / 1,580", "counted in the item held most: 79 x 20 Minion's, the held items are worth 25")
eq(sub(adv, "To Revered", "items").tooltip[2][1], "1,555 more Minion's Scourgestone", "the Need column of that row")
eq(sub(adv, "To Revered", "items").tooltip[3][1], "78 x 1 Corruptor's Scourgestone (+25 each)")
local adRows = {}
for _, r in ipairs(adv.rows) do adRows[r.itemID] = r end
eq(table.concat(adRows[12840].cells, "|"), "6|25|1,555|+25", "78 x 20 less the 5 left after the held turn-in")
eq(table.concat(adRows[12841].cells, "|"), "3|8|772|-", "78 x 10 less the 8 held")
eq(table.concat(adRows[12843].cells, "|"), "1|0|78|-")
eq(adRows[12841].colors[4], "grey"); eq(adRows[12841].tooltip[4][1], "2 more for a turn-in."); eq(adRows[12841].tooltip[4][2], "grey")
eq(adRows[12843].tooltip[4][1], "1 more for a turn-in.")

local mixed = T.Build({ { id = 8466, rep = 50, items = { 21377 } }, { id = 8469, rep = 75, items = { 21383 } } },
    { [8466] = { [21377] = 5 }, [8469] = { [21383] = 5 } }, {}, {})
local mv = V(model({ turnIns = mixed, held = {}, value = 0, valueToNext = 0, perItem = {}, left = {}, sAfter = 12200 }))
eq(sub(mv, "To Revered", "items").value, "0 / 880", "different rep per turn-in: still counted in one item")
eq(sub(mv, "To Revered", "items").tooltip[2][1], "880 more Deadwood Headdress Feather")
eq(sub(mv, "To Revered", "items").tooltip[3][1], "118 x 5 Winterfall Spirit Beads (+75 each)")
eq(sub(mv, "To Revered", "items").tooltip[4][1], "176 x 5 Deadwood Headdress Feather (+50 each)")

local unknownCount = T.Build({ { id = 7900, rep = 100, items = { 11407 } } }, {}, {}, {})
local uv = V(model({ turnIns = unknownCount, held = { [11407] = 4 }, looted = {}, value = 0, valueToNext = 0, perItem = {}, left = {},
    itemNames = { [11407] = { name = "Torn Bear Pelt", quality = 1 } } }))
eq(table.concat(uv.rows[1].cells, "|"), "0|4|-|?", "an unknown count: ? for rep, - for need")
eq(uv.rows[1].tooltip[4][1], "Turn-in count not known yet.")
eq(sub(uv, "To Revered", "items"), nil, "no turn-in count without a known count"); eq(sub(uv, "To Revered", "rep"), nil)

local paws = T.Build({ { id = 7899, rep = 100, items = { 5134 }, maxRep = 500 }, { id = 8466, rep = 100, items = { 21377 } } },
    { [7899] = { [5134] = 5 }, [8466] = { [21377] = 5 } }, {}, {})
local neutral = { currentStanding = 250, nextReactionThreshold = 3000, currentReactionThreshold = 0, reaction = 4 }
local function pawModel(list)
    return model({ data = neutral, turnIns = list, held = {}, looted = { [5134] = 1, [21377] = 1 }, value = 0, valueToNext = 0,
        perItem = {}, left = {}, sAfter = 250, killCap = nil,
        itemNames = { [5134] = { name = "Small Furry Paw", quality = 1 }, [21377] = { name = "Deadwood Headdress Feather", quality = 1 } } })
end
local pv = V(pawModel(paws))
local pawRows = {}
for _, r in ipairs(pv.rows) do pawRows[r.itemID] = r end
eq(pawRows[5134].cells[3], "15", "a cap at 500 inside Neutral: 3 turn-ins of 5, not 28")
eq(pawRows[5134].tooltip[5][1], "Need counts up to the cap at Neutral 500."); eq(pawRows[5134].tooltip[5][2], "grey")
eq(pawRows[21377].cells[3], "140", "the uncapped turn-in counts the whole 2,750"); eq(pawRows[21377].tooltip[5], nil)
local pawHandIn = sub(pv, "To Friendly", "items")
eq(pawHandIn.value, "0 / 140", "counted in an item of a turn-in that covers the standing, not the capped paws")
eq(pawHandIn.tooltip[2][1], "140 more Deadwood Headdress Feather")
eq(pawHandIn.tooltip[3][1], "3 x 5 Small Furry Paw (+100 each), capped at Neutral 500"); eq(pawHandIn.tooltip[3][2], "grey")
eq(pawHandIn.tooltip[4][1], "28 x 5 Deadwood Headdress Feather (+100 each)"); eq(pawHandIn.tooltip[4][2], "white")
local onlyPaws = V(pawModel(T.Build({ { id = 7899, rep = 100, items = { 5134 }, maxRep = 500 } }, { [7899] = { [5134] = 5 } }, {}, {})))
eq(sub(onlyPaws, "To Friendly", "rep").value, "0 / 2,750", "no turn-in covers the standing: held rep of the rep needed")
eq(sub(onlyPaws, "To Friendly", "rep").tooltip[3][1], "3 x 5 Small Furry Paw (+100 each), capped at Neutral 500")
eq(onlyPaws.rows[1].cells[3], "15")

local noData = V(model({ clear = { "data" }, start = -3000, value = 0, valueToNext = 0, perItem = {} }))
ok(line(noData, "Standing").value:find("Unfriendly", 1, true), "no faction data: the standing from the faction's start")
eq(labels(noData):find("To ", 1, true), nil, "no faction data: no To sections")
eq(noData.bar, nil, "no faction data: no standing bar")

do
    local m = model()
    local H = ns.RepTrackerLines.HeldValue
    eq(H(m), m.value, "HeldValue is the value the Held items line shows")
    eq("+" .. ns.UI.FormatNumber(H(m)) .. " rep", line(V(m), "Held items").value)
    eq(H(model({ hasTurnIns = false })), nil, "nil without turn-ins")
    eq(H(model({ value = false, hasTurnIns = true })), 0, "a missing value reads 0")
end
