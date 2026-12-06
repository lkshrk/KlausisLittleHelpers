local saved = {}
local function Stub(values)
    for k, v in pairs(values) do
        if saved[k] == nil then saved[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end
local profile, char = { features = {} }, {}
Stub({
    GetBuildInfo = function() return nil, nil, nil, 16001 end,
    CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end,
    LibStub = function(name) if name == "AceDB-3.0" then return { New = function() return { profile = profile, char = char } end } end end,
})
local good, problem = pcall(function()
addon("Core/Core.lua"); ns.IS_FOREVER = true
addon("Features/RepFinder/Logic/Grouping.lua"); addon("Features/RepFinder/State.lua")
ns.RegisterFeature({ key = "RepFinder", alwaysOn = true, enable = function() end,
    defaults = { hideFinished = false, collapsed = { repeatable = true, later = true } } })
local R = ns.RepFinder
local function Starred(id)
    for _, v in ipairs(R.Favourites()) do if v == id then return true end end
    return false
end
eq(R.Settings().hideFinished, false); eq(R.IsCollapsed("repeatable"), true); eq(R.IsCollapsed("later"), true)
R.ToggleHideFinished(); eq(R.Settings().hideFinished, true)
R.SetCollapsed("later", false); eq(R.IsCollapsed("later"), false); eq(R.IsCollapsed("repeatable"), true)
local function FM(fid, ids) local recs = {} for _, id in ipairs(ids) do recs[id] = { id = id } end
    return { faction = { id = fid }, recs = recs, groups = { zones = { { quests = { recs[ids[1]] } } }, repeatable = {}, later = {} } } end
local model = { factions = {}, byId = { [576] = FM(576, { 100, 101 }), [809] = FM(809, { 200 }) } }
model.factions = { model.byId[576], model.byId[809] }
R.Settings().lastFaction = 809; R.Reconcile(model); eq(R.view.faction, 809, "reopens the last faction")
eq(R.view.selected[809], 200, "first available quest selected")
R.OpenFaction(576); eq(R.Settings().lastFaction, 576); R.SelectStep(576, 101); R.ToggleChain(576, { id = 101 })
R.Reconcile(model); eq(R.view.selected[576], 101, "refresh keeps the selection"); eq(R.view.expanded[101], true)
model.byId[576] = FM(576, { 100 }); model.factions[1] = model.byId[576]
R.Reconcile(model); eq(R.view.selected[576], 100, "a gone quest falls back to the first"); eq(R.view.expanded[101], nil)
model.byId[576].extra = { [181] = { id = 181, outside = true } }
R.SelectStep(576, 181); R.Reconcile(model)
eq(R.view.selected[576], 181, "an outside chain step stays selected")
model.byId[576].extra = nil; R.Reconcile(model); eq(R.view.selected[576], 100, "a gone outside step falls back")
R.view.expanded[100] = true
R.StepFaction(model, 1); eq(R.view.faction, 809); eq(next(R.view.expanded), nil, "switching factions clears the open chain")
R.StepFaction(model, 1); eq(R.view.faction, 576, "wraps")
R.StepFaction(model, -1); eq(R.view.faction, 809, "steps back"); R.StepFaction(model, 1)
local chained = { id = 300, chain = { { id = 299 }, { id = 300 } } }
R.view.expanded = {}
R.SelectRow(576, chained); eq(R.view.selected[576], 300, "a row click selects"); eq(R.view.expanded[300], true, "and expands its chain")
R.SelectRow(576, chained); eq(R.view.expanded[300], nil, "clicking the row of an open chain collapses it"); eq(R.view.selected[576], 300)
R.SelectRow(576, chained); eq(R.view.expanded[300], true, "and the next click opens it again")
R.SelectRow(576, { id = 301, chain = {} }); eq(R.view.selected[576], 301); eq(R.view.expanded[301], nil, "no chain, nothing to expand")
eq(R.view.expanded[300], nil, "selecting another entry collapses the open chain")
R.ToggleChain(576, chained); eq(R.view.expanded[300], true, "the chain icon opens it"); eq(R.view.selected[576], 300)
R.ToggleChain(576, chained); eq(R.view.expanded[300], nil, "and collapses it like the row")
R.view.expanded = {}
do
    local steps = { { id = 400 }, { id = 401 }, { id = 402 } }
    local rep = { id = 401, chain = steps, entry = { key = 400, chain = steps, members = { [400] = true, [401] = true, [402] = true } } }
    local step = { id = 402, chain = steps }
    local fm = { faction = { id = 576 }, recs = { [401] = rep, [402] = step }, entries = { rep }, memberOf = { [400] = 401, [401] = 401, [402] = 401 },
        groups = { zones = { { quests = { rep } } }, repeatable = {}, later = {} } }
    eq(R.ExpandKey(rep), 400, "a chain entry expands by its head"); eq(R.ExpandKey({ id = 7 }), 7)
    R.SelectRow(576, rep); eq(R.view.selected[576], 401); eq(R.view.expanded[400], true, "a row click expands the entry"); eq(R.view.expanded[401], nil)
    R.ToggleChain(576, rep, fm); eq(R.view.expanded[400], nil)
    eq(R.EntryOf(fm, 402), rep); eq(R.EntryOf(fm, 999), nil); eq(R.EntryOf({ recs = {} }, 402), nil)
    local saved576 = model.byId[576]
    model.byId[576] = fm; R.view.faction = 576
    R.view.expanded = {}; R.SelectStep(576, 402); R.Reconcile(model)
    eq(R.view.selected[576], 402, "a later step stays selected"); eq(R.view.expanded[400], true, "and its entry expands")
    R.view.expanded = {}; R.SelectStep(576, 401); R.Reconcile(model); eq(R.view.expanded[400], nil, "selecting the representative itself expands nothing")
    R.view.expanded = { [999] = true }; R.SelectStep(576, 402); R.Reconcile(model)
    eq(R.view.expanded[999], nil, "selecting a later step from outside collapses any other chain"); eq(R.view.expanded[400], true)
    R.SelectStep(576, 401); R.Reconcile(model); eq(R.view.expanded[400], true, "selecting the open chain's own representative keeps it open")
    R.view.expanded = { [400] = true, [401] = true }
    R.Reconcile(model); eq(R.view.expanded[400], true, "a head key survives though the head has no record"); eq(R.view.expanded[401], nil, "a key that names no chain head is pruned")
    local b1 = { id = 11, entry = { key = "10>11", head = 10, chain = steps } }
    local b2 = { id = 12, entry = { key = "10>12", head = 10, chain = steps } }
    local branched = { faction = { id = 576 }, recs = { [11] = b1, [12] = b2 }, entries = { b1, b2 }, memberOf = { [11] = 11, [12] = 12 },
        groups = { zones = { { quests = { b1, b2 } } }, repeatable = {}, later = {} } }
    R.view.expanded = {}
    R.SelectRow(576, b1); eq(R.view.expanded["10>11"], true); eq(R.view.expanded["10>12"], nil, "expanding one branch leaves the other collapsed")
    R.view.expanded = { [10] = true }; model.byId[576] = branched; R.view.selected[576] = 11
    R.Reconcile(model)
    eq(R.view.expanded["10>11"], true, "an expanded head carries over to the branch holding the selection"); eq(R.view.expanded["10>12"], nil, "only one chain stays open"); eq(R.view.expanded[10], nil)
    R.view.expanded = { [10] = true }; R.view.selected[576] = 99; R.Reconcile(model)
    eq(R.view.expanded["10>11"], true, "without a selection in either branch the first key wins"); eq(R.view.expanded["10>12"], nil)
    R.view.expanded = { [10] = true }; R.view.selected[576] = 12; R.Reconcile(model)
    eq(R.view.expanded["10>12"], true, "the second branch holding the selection stays open"); eq(R.view.expanded["10>11"], nil)
    local function Rejoined(id, members)
        local set = {}
        for _, m in ipairs(members) do set[m] = true end
        local rec = { id = id, entry = { key = 10, head = 10, chain = steps, members = set } }
        model.byId[576] = { faction = { id = 576 }, recs = { [id] = rec }, entries = { rec }, memberOf = { [id] = id },
            groups = { zones = { { quests = { rec } } }, repeatable = {}, later = {} } }
        R.view.selected[576] = id
    end
    Rejoined(13, { 10, 11, 13 })
    R.view.expanded = { ["10>11"] = true }
    R.Reconcile(model); eq(R.view.expanded[10], true, "a branch key falls back to its head when the branches rejoin one entry")
    Rejoined(12, { 10, 12 })
    R.view.expanded = { ["10>11"] = true }
    R.Reconcile(model); eq(R.view.expanded[10], nil, "B1 expanded, B2 collapsed: B1 finishing leaves B2 collapsed")
    R.view.expanded = { ["10>12"] = true }
    R.Reconcile(model); eq(R.view.expanded[10], true, "B2 expanded: B1 finishing keeps B2's entry expanded")
    model.byId[576] = saved576; R.view.expanded = {}
end
do
    local steps = { { id = 500, state = "done" }, { id = 501, state = "todo" }, { id = 502, state = "current" } }
    local blocked = { id = 501, canStart = false }
    local rep = { id = 502, inProgress = true, entry = { key = 500, chain = steps } }
    local fm = { faction = { id = 576 }, recs = { [500] = { id = 500 }, [501] = blocked, [502] = rep }, memberOf = { [500] = 502, [501] = 502, [502] = 502 } }
    R.view.expanded, R.view.selected[576] = {}, nil
    R.SelectRow(576, rep, fm)
    eq(R.view.selected[576], 501, "opening a chain selects its first step not completed, even one that cannot start")
    eq(R.view.expanded[500], true, "the expansion key is the chain head"); eq(R.view.expanded[502], nil); eq(R.view.expanded[501], nil)
    R.SelectStep(576, 502); eq(R.view.selected[576], 502, "a step click selects that step"); eq(R.view.expanded[500], true, "and keeps the chain open")
    R.SelectStep(576, 501); eq(R.view.selected[576], 501); eq(R.view.expanded[500], true)
    R.SelectRow(576, rep, fm); eq(R.view.expanded[500], nil, "a row click on an open chain collapses it"); eq(R.view.selected[576], 502, "and selects the row's quest")
    R.ToggleChain(576, rep, fm); eq(R.view.expanded[500], true); eq(R.view.selected[576], 501, "opening by the chain icon selects the first open step too")
    R.ToggleChain(576, rep, fm); eq(R.view.expanded[500], nil, "the chain icon collapses"); eq(R.view.selected[576], 502, "like the row")
    R.SelectRow(576, rep, fm)

    local lead = { { id = 600, state = "current" }, { id = 601, state = "todo" }, { id = 602, state = "todo" } }
    local last = { id = 602, canStart = false, entry = { key = 600, chain = lead } }
    local outside = { faction = { id = 576 }, recs = { [602] = last }, extra = { [600] = { id = 600, outside = true, rep = 0 }, [601] = { id = 601, outside = true, rep = 0 } },
        memberOf = { [602] = 602 } }
    R.SelectRow(576, last, outside); eq(R.view.selected[576], 600, "lead-in steps without reputation still come first")
    eq(R.view.expanded[600], true); eq(R.view.expanded[500], nil, "opening a chain collapses the other one")
    R.ToggleChain(576, rep, fm); eq(R.view.expanded[500], true); eq(R.view.expanded[600], nil, "the chain icon also opens only one")

    local bare = { { id = 700, state = "todo" }, { id = 701, state = "todo" } }
    local only = { id = 701, entry = { key = 700, chain = bare } }
    R.view.expanded = {}
    R.SelectRow(576, only, { faction = { id = 576 }, recs = {} }); eq(R.view.selected[576], 701, "no step with a record keeps the representative")
    R.view.expanded = {}
end
do
    local function Entry(id, chain) return { id = id, chain = chain, entry = { key = id, head = id, chain = chain, members = {} } } end
    local c20 = { { id = 20, state = "current" }, { id = 22, state = "todo" } }
    local c21 = { { id = 21, state = "current" }, { id = 22, state = "todo" } }
    local e20, e21, shared = Entry(20, c20), Entry(21, c21), { id = 22 }
    local merge = { faction = { id = 576 }, recs = { [20] = e20, [21] = e21, [22] = shared }, entries = { e20, e21 },
        memberOf = { [20] = 20, [21] = 21, [22] = 20 }, groups = { zones = { { quests = { e20, e21 } } }, repeatable = {}, later = {} } }
    R.view.expanded = {}
    R.SelectRow(576, e21, merge); eq(R.view.expanded[21], true)
    R.SelectStep(576, 22); eq(R.view.selected[576], 22, "a step click selects the shared step")
    eq(R.view.expanded[21], true, "inside the chain it was clicked in"); eq(R.view.expanded[20], nil, "without switching to the other chain")

    local saved576 = model.byId[576]
    local steps = { { id = 400, state = "done" }, { id = 401, state = "current" }, { id = 402, state = "todo" } }
    local rep = { id = 402, canStart = false, entry = { key = 400, head = 400, chain = steps } }
    local x401 = { id = 401, outside = true }
    local plain = { id = 500 }
    local fm = { faction = { id = 576 }, recs = { [402] = rep, [500] = plain }, extra = { [401] = x401 }, entries = { plain, rep },
        memberOf = { [400] = 402, [401] = 402, [402] = 402, [500] = 500 }, groups = { zones = { { quests = { plain, rep } } }, repeatable = {}, later = {} } }
    model.byId[576] = fm; R.view.faction = 576
    R.view.expanded = { [400] = true }; R.view.selected[576] = 401
    R.OpenFaction(809); R.Reconcile(model); eq(R.view.expanded[400], nil, "another faction prunes the key")
    R.OpenFaction(576); R.Reconcile(model)
    eq(R.view.selected[576], 401); eq(R.view.expanded[400], true, "coming back reopens the chain that holds the selected step")
    R.view.expanded = {}; R.view.selected[576] = 402; R.Reconcile(model); eq(R.view.expanded[400], nil, "a selected representative opens nothing")

    R.view.expanded = { [400] = true }; R.view.selected[576] = 401
    fm.extra = {}; steps[2].state = "done"; steps[3].state = "current"
    R.Reconcile(model)
    eq(R.view.selected[576], 402, "a vanished step falls back to the open chain's next step"); eq(R.view.expanded[400], true, "and the chain stays open")
    model.byId[576] = saved576; R.view.expanded = {}
end
model.byId[576] = nil; model.factions = { model.byId[809] }; R.Reconcile(model); eq(R.view.faction, nil, "a missing faction shows the overview")
R.OpenFaction(809); R.ShowOverview(); eq(R.view.faction, nil); eq(R.Settings().lastFaction, nil); eq(R.Back, nil, "no Back step: Escape closes the window")
R.Settings().lastFaction = 12345; R.view.faction = nil; R.Reconcile(model); eq(R.view.faction, nil, "a stale last faction is ignored")
R.Settings().lastFaction = 809; R.Reconcile({ loading = true, factions = {}, byId = {} }); eq(R.view.faction, nil, "loading changes nothing")
R.Reconcile({ notice = "x", factions = {}, byId = {} }); eq(R.view.faction, nil, "a notice changes nothing")
R.Settings().lastFaction = 12345; R.view.faction = nil; R.Reconcile(model); eq(R.Settings().lastFaction, nil, "a stale last faction is cleared")
R.Settings().lastFaction = 809; R.view.faction = nil; R.Reconcile(model); eq(R.view.faction, 809)
model.byId[809].groups = { zones = {}, repeatable = {}, later = {} }; model.byId[809].recs = {}; R.view.selected[809] = 200; R.Reconcile(model)
eq(R.view.selected[809], nil, "empty groups select nothing")
model.byId[809].recs = { [200] = { id = 200 } }; R.SelectStep(809, 200); eq(R.view.selected[809], 200); R.Reconcile(model)
R.ShowOverview(); eq(R.view.selected[809], 200, "going back keeps the selection")
do
    local three = { byId = { [1] = FM(1, { 10 }), [2] = FM(2, { 20 }), [3] = FM(3, { 30 }) } }
    three.factions = { three.byId[1], three.byId[2], three.byId[3] }
    R.ShowOverview(); R.StepFaction(three, -1); eq(R.view.faction, 3, "back from the overview is the last faction")
    R.ShowOverview(); R.StepFaction(three, 1); eq(R.view.faction, 1, "forward from the overview is the first faction")
    R.OpenFaction(99); R.StepFaction(three, -1); eq(R.view.faction, 3, "back from a faction not shown is the last faction")
    R.OpenFaction(99); R.StepFaction(three, 1); eq(R.view.faction, 1, "forward from a faction not shown is the first faction")
    R.ShowOverview()
end
do
    local function F(id, name, group) return { faction = { id = id, name = name, group = group }, discovered = true, available = 1 } end
    R.ToggleFavourite(30); R.ToggleFavourite(10); eq(R.Favourites()[1], 30, "star order kept"); eq(R.Favourites()[2], 10)
    eq(Starred(30), true); eq(Starred(99), false)
    R.ToggleFavourite(30); eq(Starred(30), false, "unstar removes"); eq(#R.Favourites(), 1)
    R.ToggleFavourite(10); eq(#R.Favourites(), 0, "toggling twice restores")
    eq(R.OverviewFilter(), "all"); R.SetOverviewFilter("quests"); eq(R.OverviewFilter(), "quests")
    R.SetOverviewFilter("bogus"); eq(R.OverviewFilter(), "all", "unknown filter falls back to all")
    eq(R.IsKindCollapsed("cities"), false); R.SetKindCollapsed("cities", true)
    eq(R.IsKindCollapsed("cities"), true); eq(R.IsKindCollapsed("writs"), false, "collapsed per kind")
    R.SetKindCollapsed("cities", false); eq(R.IsKindCollapsed("cities"), false)
    R.ToggleFavourite(7); R.SetOverviewFilter("discovered"); R.SetKindCollapsed("writs", true)
    local db = ns.GetDB(); local mine = db.char; db.char = {}
    eq(#R.Favourites(), 0, "another character has its own favourites"); eq(R.OverviewFilter(), "all"); eq(R.IsKindCollapsed("writs"), false)
    R.ToggleFavourite(8); db.char = mine
    eq(R.Favourites()[1], 7, "first character keeps its list"); eq(#R.Favourites(), 1)
    ns.ResetFeature("RepFinder"); eq(R.Favourites()[1], 7, "a settings reset leaves favourites"); eq(R.OverviewFilter(), "discovered")
    R.SetSearch("abc"); eq(R.view.search, "abc"); R.SetSearch(""); eq(R.view.search, nil, "empty search is nil")
    R.SetSearch("  abc  "); eq(R.view.search, "abc", "search is trimmed"); R.SetSearch("   "); eq(R.view.search, nil, "blank search is nil")
    R.SetSearch("abc"); R.SetSearch(nil); eq(R.view.search, nil, "nil search clears")
    R.SetKindCollapsed("nonsense", true); eq(R.IsKindCollapsed("nonsense"), true, "unknown kind key is stored harmlessly")
    local layout = ns.RepFinderLogic.OverviewLayout({}, R.OverviewOptions()); eq(layout.empty, true, "unknown collapsed key does not break layout")
    R.SetKindCollapsed("nonsense", false); eq(R.IsKindCollapsed("nonsense"), false)
    do
        local pdb = ns.GetDB(); local oldProfile = pdb.profile
        pdb.profile = { features = {} }
        eq(R.Favourites()[1], 7, "favourites survive a profile switch"); eq(R.OverviewFilter(), "discovered"); eq(R.IsKindCollapsed("writs"), true)
        for k in pairs(pdb.profile) do pdb.profile[k] = nil end
        pdb.profile.features = {}
        eq(R.Favourites()[1], 7, "favourites survive a profile reset"); eq(R.OverviewFilter(), "discovered"); eq(R.IsKindCollapsed("writs"), true)
        pdb.profile = { features = { RepFinder = { hideFinished = true, collapsed = { repeatable = false } } } }
        eq(R.Favourites()[1], 7, "favourites survive a profile copy"); eq(R.OverviewFilter(), "discovered"); eq(R.IsKindCollapsed("writs"), true)
        pdb.profile = oldProfile
    end
    R.SetSearch("abc"); R.SessionStart(); eq(R.view.search, nil, "a session start clears the search")
    eq(R.OverviewOptions().hideCompleted, false); eq(R.OverviewOptions().filter, "discovered")
    R.SetOverviewFilter("all"); R.ToggleFavourite(7)
    local a, b, c = F(1, "Alpha", "classic"), F(2, "Beta", "classic"), F(3, "Gamma", "cities")
    local m = { factions = { a, b, c }, byId = { [1] = a, [2] = b, [3] = c } }
    R.ToggleFavourite(3)
    R.ShowOverview(); eq(R.StepTarget(m, 1), 3, "the target without opening it"); eq(R.view.faction, nil); eq(R.StepTarget(m, -1), 2)
    R.StepFaction(m, 1); eq(R.view.faction, 3, "forward starts at the shelf head")
    eq(R.StepTarget(m, 1), 1); eq(R.StepTarget({ factions = {}, byId = {} }, 1), nil, "no order, no target")
    R.StepFaction(m, 1); eq(R.view.faction, 1, "then display order"); R.StepFaction(m, 1); eq(R.view.faction, 2)
    R.StepFaction(m, 1); eq(R.view.faction, 3, "wraps in display order"); R.StepFaction(m, -1); eq(R.view.faction, 2)
    R.ShowOverview(); R.StepFaction(m, -1); eq(R.view.faction, 2, "back starts at the last")
    R.OpenFaction(99); R.StepFaction(m, 1); eq(R.view.faction, 3, "an unlisted open faction starts at the first")
    R.SetKindCollapsed("classic", true); R.OpenFaction(3); R.StepFaction(m, 1); eq(R.view.faction, 3, "collapsed kinds are skipped")
    R.SetKindCollapsed("classic", false)
    R.ToggleFavourite(4242); eq(Starred(4242), true, "an id missing from the model can be starred")
    R.OpenFaction(3); R.StepFaction(m, 1); eq(R.view.faction, 1, "stale favourites are skipped")
    R.StepFaction(m, -1); R.StepFaction(m, -1); eq(R.view.faction, 2, "and wrap back over them")
    R.ToggleFavourite(4242); R.ToggleFavourite(3)
    R.OpenFaction(1); R.StepFaction({ factions = {}, byId = {} }, 1); eq(R.view.faction, 1, "empty order is a no-op")
    R.ShowOverview()
end
do
    local function G(id, avail, group)
        return { faction = { id = id, name = "F" .. id, group = group or "forever" }, available = avail, repNow = avail * 10, exalted = false, discovered = true,
            recs = {}, groups = { zones = {}, repeatable = {}, later = {} } }
    end
    local a, b, c, d = G(1, 4), G(2, 3), G(3, 2), G(4, 1)
    local m = { factions = { a, b, c, d }, byId = { [1] = a, [2] = b, [3] = c, [4] = d } }
    R.SetOverviewFilter("quests")
    R.OpenFaction(3); R.Reconcile(m)
    c.available, c.repNow = 0, 0; R.Reconcile(m)
    R.StepFaction(m, 1); eq(R.view.faction, 4, "next from a faction the filter dropped is the one after its place")
    c.available, c.repNow = 2, 20; R.OpenFaction(3); R.Reconcile(m); c.available, c.repNow = 0, 0; R.Reconcile(m)
    R.StepFaction(m, -1); eq(R.view.faction, 2, "prev from it is the one before its place")
    R.StepFaction(m, 1); eq(R.view.faction, 4, "a stepped-to faction keeps the walk going")
    c.available, c.repNow = 2, 20; R.OpenFaction(3); R.Reconcile(m)
    b.available, b.repNow, c.available, c.repNow = 0, 0, 0, 0; R.Reconcile(m)
    R.StepFaction(m, -1); eq(R.view.faction, 1, "dropped neighbours are walked over")
    b.available, b.repNow, c.available, c.repNow = 3, 30, 2, 20
    R.SetOverviewFilter("all")
    R.OpenFaction(3); R.Reconcile(m)
    c.exalted = true; R.ToggleHideFinished(); R.Reconcile(m)
    R.StepFaction(m, 1); eq(R.view.faction, 4, "an Exalted faction under Hide completed steps on from its place")
    R.ToggleHideFinished(); c.exalted = false
    local e, f = G(5, 2, "classic"), G(6, 1, "classic")
    local g = G(7, 1, "cities")
    local m2 = { factions = { a, b, e, f, g }, byId = { [1] = a, [2] = b, [5] = e, [6] = f, [7] = g } }
    R.SetSearch("f6"); R.OpenFaction(6); R.Reconcile(m2)
    R.SetSearch(nil); R.SetKindCollapsed("classic", true); R.Reconcile(m2)
    R.StepFaction(m2, -1); eq(R.view.faction, 2, "a faction opened from a search in a collapsed kind steps from its unfiltered place")
    R.OpenFaction(6); R.StepFaction(m2, 1); eq(R.view.faction, 7, "and forward to the next kind")
    R.SetKindCollapsed("classic", false)
    R.OpenFaction(1); R.Reconcile(m2); ok(R.view.trail, "an open faction leaves a trail")
    R.ShowOverview(); eq(R.view.trail, nil, "the overview clears the trail")
    R.OpenFaction(1); R.Reconcile(m2); R.SelectionOpened(); eq(R.view.trail, nil, "opening the window clears it")
    R.OpenFaction(1); R.Reconcile(m2); R.SessionStart(); eq(R.view.trail, nil, "a session start clears it")
    R.SetSearch("f6"); R.OpenFaction(6); R.Reconcile(m2); eq(R.view.trail, nil, "no trail is recorded while searching")
    R.StepFaction(m2, 1); eq(R.view.trail, nil, "nor by a step while searching")
    R.SetSearch(nil); R.ShowOverview()
end
rawset(R.Settings(), "collapsed", false); eq(R.IsCollapsed("later"), true, "missing collapsed table uses the defaults")
R.SetCollapsed("later", false); eq(R.IsCollapsed("later"), false); eq(R.IsCollapsed("repeatable"), true)
R.Settings().collapsed = {}; eq(R.IsCollapsed("repeatable"), true, "an absent key keeps its default")
ns.ResetFeature("RepFinder"); eq(R.Settings().hideFinished, false, "reset restores defaults"); eq(R.IsCollapsed("later"), true)
end)
for k, v in pairs(saved) do _G[k] = v[1] end
if not good then error(problem, 0) end
