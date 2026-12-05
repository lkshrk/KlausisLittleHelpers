addon("Features/RepFinder/Logic/Standing.lua"); addon("Features/RepFinder/Logic/Requirements.lua")
local L = ns.RepFinderLogic
local ctx = { level = 60, standing = function(id) return id == 576 and 1969 or 9500 end,
    factionName = function(id) return ({ [576] = "Timbermaw Hold", [529] = "Argent Dawn" })[id] end,
    questName = function(id) return "Barkskin Breakout" end }
local r = L.Requirements({ level = 55, minRep = { 576, 3000 }, prereqs = { 91698 }, giver = {} }, ctx)
eq(#r, 3)
eq(r[1].text, "Level 55"); eq(r[1].met, true)
eq(r[2].text, "Friendly with Timbermaw Hold"); eq(r[2].met, false)
eq(r[3].text, "Complete Barkskin Breakout"); eq(r[3].met, false)
eq(L.HasUnmet(r), true); eq(L.Reason(r, {}), "Needs Friendly")
local other = L.Requirements({ minRep = { 529, 9000 }, prereqs = {}, giver = {} }, ctx)
eq(other[1].text, "Honored with Argent Dawn", "names the faction of the requirement")
eq(other[1].met, true, "uses that faction's standing")
local item = L.Requirements({ prereqs = {}, startItem = { id = 5, name = "Deadwood Ritual Totem", have = 0 } }, ctx)
eq(item[1].text, "Have Deadwood Ritual Totem"); eq(L.Reason(item, {}), "Starts from an item")
local q = L.Requirements({ prereqs = {}, state = "blocked", blockedText = "Unavailable: Another breadcrumb is active", giver = {} }, ctx)
eq(q[1].kind, "other"); eq(q[1].text, "Another breadcrumb is active"); eq(q[1].met, false)
local free = L.Requirements({ level = 58, prereqs = {}, state = "open" }, ctx)
eq(L.HasUnmet(free), false); eq(L.Reason(free, { prereqs = {} }), "Quest giver unknown")
eq(L.Reason(free, { giver = {} }), nil)
eq(L.Reason(L.Requirements({ level = 61, prereqs = {} }, ctx), {}), "Needs level 61")
local bark = { standing = function() return -1354 end,
    factionName = function(id) return id == 2747 and "Barkskin Burrow" or nil end, questName = ctx.questName, level = 60 }
local b = L.Requirements({ minRep = { 2747, 0 }, prereqs = {}, giver = {} }, bark)
eq(b[1].text, "Neutral with Barkskin Burrow"); eq(b[1].met, false); eq(L.Reason(b, {}), "Needs Neutral")
local blank = L.Requirements({ prereqs = {}, state = "blocked", giver = {} }, ctx)
eq(#blank, 1); eq(blank[1].kind, "other"); eq(blank[1].text, "Not available yet"); eq(L.Reason(blank, {}), "Not available yet")
local gated = L.Requirements({ level = 61, prereqs = {}, state = "blocked", blockedText = "Unavailable: level", giver = {} }, ctx)
eq(#gated, 1, "no other line when another line is unmet"); eq(gated[1].kind, "level")
local held = L.Requirements({ prereqs = {}, startItem = { id = 5, name = "Deadwood Ritual Totem", have = 1 } }, ctx)
eq(held[1].met, true); eq(L.Reason(held, { startItem = {} }), nil)
local unnamed = L.Requirements({ minRep = { 9999, 0 }, prereqs = { 77 } }, { level = 60, standing = function() return 0 end,
    factionName = function() return nil end, questName = function() return nil end })
eq(unnamed[1].text, "Neutral with Faction 9999"); eq(unnamed[2].text, "Complete Quest 77")
local infos = { [1] = { state = "available", giver = { name = "Ekkal" } }, [2] = { state = "progress", giver = { name = "Ekkal" } },
    [3] = { state = "unavailable", giver = { name = "Ekkal" } }, [5] = { state = "available" } }
local octx = setmetatable({ outside = function(id) return infos[id] end }, { __index = ctx })
local o = L.Requirements({ prereqs = { 1, 2, 3, 4, 5 }, giver = {} }, octx)
eq(o[1].text, "Complete Barkskin Breakout (available now)"); eq(o[1].questId, 1); eq(o[1].outside, "available")
eq(o[1].routable, true, "an available outside prerequisite with a giver routes"); eq(o[1].giver.name, "Ekkal"); eq(o[1].met, false)
eq(o[2].text, "Complete Barkskin Breakout (in progress)"); eq(o[2].routable, false)
eq(o[3].text, "Complete Barkskin Breakout (not available yet)"); eq(o[3].routable, false)
eq(o[4].text, "Complete Barkskin Breakout", "a prerequisite in the faction's set has no state"); eq(o[4].outside, nil); eq(o[4].routable, false)
eq(o[5].routable, false, "no giver, no route")
eq(L.Reason(o, {}), "After Barkskin Breakout")
