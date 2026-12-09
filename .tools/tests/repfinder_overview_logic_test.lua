addon("Features/RepFinder/Data/Factions.lua"); addon("Features/RepFinder/Logic/Grouping.lua")
local L = ns.RepFinderLogic

local function F(id, name, group, extra)
    local fm = { faction = { id = id, name = name, group = group }, available = 0, repNow = 0, exalted = false, discovered = true }
    for k, v in pairs(extra or {}) do fm[k] = v end
    return fm
end
local function ids(list)
    local out = {}
    for i, fm in ipairs(list) do out[i] = fm.faction.id end
    return table.concat(out, ",")
end
local function groupKeys(layout)
    local out = {}
    for i, g in ipairs(layout.groups) do out[i] = g.key end
    return table.concat(out, ",")
end

eq(#L.OVERVIEW_KINDS, 6)
for i, key in ipairs({ "forever", "classic", "cities", "writs", "battlegrounds", "currencies" }) do eq(L.OVERVIEW_KINDS[i].key, key) end
eq(L.OVERVIEW_KINDS[1].name, "Forever"); eq(L.OVERVIEW_KINDS[5].name, "Battlegrounds"); eq(L.OVERVIEW_KINDS[6].name, "Currencies")

local list = {
    F(1, "Bg", "battlegrounds"), F(2, "Writ", "writs"), F(3, "Old", nil), F(4, "Fore", "forever"), F(5, "Odd", "mystery"), F(6, "City", "cities"),
}
local lay = L.OverviewLayout(list, { filter = "all" })
eq(groupKeys(lay), "forever,classic,cities,writs,battlegrounds", "kind order")
eq(ids(lay.groups[2].factions), "5,3", "missing and unknown kinds are Classic")
eq(lay.groups[1].name, "Forever"); eq(lay.groups[1].collapsed, false)
eq(ids(lay.order), "4,5,3,6,2,1")
eq(lay.empty, false); eq(#lay.shelf, 0)
eq(groupKeys(L.OverviewLayout({ F(1, "A", "writs") }, {})), "writs", "empty groups are left out and nil filter is all")

local fav = {
    F(10, "Alpha", "classic", { exalted = true, discovered = false }), F(11, "Beta", "forever", { available = 2, repNow = 100 }),
    F(12, "Gamma", "forever"), F(13, "Delta", "classic"),
}
lay = L.OverviewLayout(fav, { favourites = { 11, 10, 99 }, filter = "quests", hideCompleted = true, collapsed = { classic = true, forever = true } })
eq(ids(lay.shelf), "11,10", "shelf in star order, never filtered, collapsed or hidden; unknown ids skipped")
eq(groupKeys(lay), "forever,classic", "favourites leave their group and the others are filtered"); eq(#lay.groups[1].factions + #lay.groups[2].factions, 0)
eq(lay.groups[1].total, 1); eq(lay.groups[2].total, 1)
eq(ids(lay.order), "11,10")
eq(lay.empty, false)
lay = L.OverviewLayout(fav, { favourites = { 11 }, filter = "all" })
eq(ids(lay.groups[1].factions), "12", "a favourite is only on the shelf")

local mix = {
    F(20, "Disc", "classic", { discovered = true }), F(21, "Undisc", "classic", { discovered = false }),
    F(22, "Done", "classic", { exalted = true }), F(23, "Quests", "classic", { available = 1 }),
}
eq(ids(L.OverviewLayout(mix, { filter = "all" }).groups[1].factions), "20,23,21,22", "all keeps everything")
eq(ids(L.OverviewLayout(mix, { filter = "discovered" }).groups[1].factions), "20,23,22")
eq(ids(L.OverviewLayout(mix, { filter = "quests" }).groups[1].factions), "23")
eq(L.OverviewLayout(mix, { filter = "quests" }).groups[1].total, 4, "a group knows its size before filtering")
eq(L.OverviewLayout(mix, { filter = "all", favourites = { 20 } }).groups[1].total, 3, "a starred faction is not counted in its group")
eq(ids(L.OverviewLayout(mix, { filter = "all", hideCompleted = true }).groups[1].factions), "20,23,21")
eq(L.OverviewLayout(mix, { filter = "quests", hideCompleted = true }).empty, false)
local spent = { F(24, "Spent", "classic", { allDone = true }), F(25, "Open", "classic", { available = 1 }) }
eq(ids(L.OverviewLayout(spent, { filter = "all", hideCompleted = true }).groups[1].factions), "25", "all quests completed is completed too")
eq(ids(L.OverviewLayout(spent, { filter = "all", hideCompleted = true, favourites = { 24 } }).shelf), "24", "the shelf ignores Hide completed")
eq(ids(L.OverviewLayout(spent, { filter = "all", hideCompleted = true, search = "spent" }).order), "24", "search ignores it too")
eq(L.OverviewLayout({ F(30, "None", "classic") }, { filter = "quests" }).empty, true, "nothing matches")
eq(ids(L.OverviewLayout({ F(31, "Rep", "classic", { repeatableNow = 1 }), F(32, "None", "classic") }, { filter = "quests" }).groups[1].factions), "31",
    "a faction with only repeatables to pick up has quests now")
local none = L.OverviewLayout({ F(30, "None", "classic") }, { filter = "quests" })
eq(#none.groups, 1, "a group the filter empties stays"); eq(#none.groups[1].factions, 0); eq(none.groups[1].total, 1)
eq(#L.OverviewLayout({ F(30, "None", "classic") }, { search = "zzz" }).groups, 0, "a search hides groups without a match")

local sorted = {
    F(40, "Zed", "classic", { repNow = 50 }), F(41, "Amy", "classic", { repNow = 50 }), F(42, "Big", "classic", { repNow = 200 }),
    F(43, "Max", "classic", { repNow = 900, exalted = true }), F(44, "Low", "classic", { repNow = 0 }),
}
eq(ids(L.OverviewLayout(sorted, {}).groups[1].factions), "42,41,40,44,43", "repNow desc, name, exalted last")

local srch = {
    F(50, "Timbermaw Hold", "classic", { exalted = true, discovered = false }), F(51, "Other", "classic"), F(52, "Timber Camp", "forever"),
}
lay = L.OverviewLayout(srch, { search = "TIMBER", filter = "quests", hideCompleted = true, collapsed = { classic = true, forever = true } })
eq(ids(lay.order), "52,50", "search ignores filter, hideCompleted and collapse")
eq(lay.groups[1].collapsed, false); eq(lay.groups[2].collapsed, false)
lay = L.OverviewLayout(srch, { search = "timber", favourites = { 50 } })
eq(ids(lay.shelf), "50"); eq(ids(lay.order), "50,52")
lay = L.OverviewLayout(srch, { search = "other", favourites = { 50 } })
eq(#lay.shelf, 0, "the search narrows the shelf"); eq(ids(lay.order), "51")
lay = L.OverviewLayout(srch, { search = "(" })
eq(lay.empty, true, "a pattern character is plain text")
lay = L.OverviewLayout(srch, { search = "", filter = "quests" })
eq(lay.empty, true, "an empty search is no search")
lay = L.OverviewLayout(srch, { search = "zzz" })
eq(lay.empty, true)

lay = L.OverviewLayout(mix, { collapsed = { classic = true } })
eq(lay.groups[1].collapsed, true); eq(#lay.groups[1].factions, 4, "a collapsed group keeps its factions"); eq(#lay.order, 0)
lay = L.OverviewLayout(fav, { favourites = { 11 }, collapsed = { classic = true } })
eq(ids(lay.order), "11,12", "order skips collapsed groups")

local function E(rep, extra)
    local e = { canStart = true, rep = rep }
    for k, v in pairs(extra or {}) do e[k] = v end
    return e
end
local fm = { groups = { zones = {
    { quests = { E(100), E(40, { chainRep = { remaining = 250 }, entry = { chain = { {}, {} } } }), E(15, { chainRep = { remaining = 900 }, entry = { chain = { {} } } }), E(nil), E(60, { inProgress = true }) } },
    { quests = { E(70, { canStart = false }), E(30, { repeatable = true }), E(5) } },
}, repeatable = { E(500, { repeatable = true }) }, later = {} } }
local rep, count = L.RepNow(fm)
eq(rep, 370, "plain rep, chain remaining, nil as 0; in-progress, repeatable, blocked skipped"); eq(count, 5)
eq(select(1, L.RepNow({ groups = { zones = { { quests = { E(15, { chainRep = { remaining = 900 }, entry = { chain = { {} } } }) } } } } })), 15,
    "an entry folded as a single quest counts its own rep, as the quest list shows")
rep, count = L.RepNow({ groups = { zones = {}, repeatable = {}, later = {} } })
eq(rep, 0); eq(count, 0)
eq(select(1, L.RepNow({})), 0, "no groups"); eq(select(2, L.RepNow({})), 0)
eq(select(1, L.RepNow({ groups = {} })), 0, "no zones")
local cased = { F(60, "beta", "classic"), F(61, "Alpha", "classic"), F(62, "alpha", "classic"), F(63, "Gamma", "classic") }
eq(ids(L.OverviewLayout(cased, {}).groups[1].factions), "61,62,60,63", "names sort case-insensitively, ties by id")
eq(ids(L.OverviewLayout({ F(70, nil, "classic"), F(71, "A", "classic") }, {}).groups[1].factions), "70,71", "a nameless faction does not error")
