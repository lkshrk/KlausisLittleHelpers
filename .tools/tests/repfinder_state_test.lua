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
eq(R.Settings().hideFinished, false); eq(R.IsCollapsed("repeatable"), true); eq(R.IsCollapsed("later"), true)
R.ToggleHideFinished(); eq(R.Settings().hideFinished, true)
R.SetCollapsed("later", false); eq(R.IsCollapsed("later"), false); eq(R.IsCollapsed("repeatable"), true)
local function FM(fid, ids) local recs = {} for _, id in ipairs(ids) do recs[id] = { id = id } end
    return { faction = { id = fid }, recs = recs, groups = { zones = { { quests = { recs[ids[1]] } } }, repeatable = {}, later = {} } } end
local model = { factions = {}, byId = { [576] = FM(576, { 100, 101 }), [809] = FM(809, { 200 }) } }
model.factions = { model.byId[576], model.byId[809] }
R.Settings().lastFaction = 809; R.Reconcile(model); eq(R.view.faction, 809, "reopens the last faction")
eq(R.view.selected[809], 200, "first available quest selected")
R.OpenFaction(576); eq(R.Settings().lastFaction, 576); R.Select(576, 101); R.ToggleExpanded(101)
R.Reconcile(model); eq(R.view.selected[576], 101, "refresh keeps the selection"); eq(R.view.expanded[101], true)
model.byId[576] = FM(576, { 100 }); model.factions[1] = model.byId[576]
R.Reconcile(model); eq(R.view.selected[576], 100, "a gone quest falls back to the first"); eq(R.view.expanded[101], nil)
R.StepFaction(model, 1); eq(R.view.faction, 809); R.StepFaction(model, 1); eq(R.view.faction, 576, "wraps")
R.StepFaction(model, -1); eq(R.view.faction, 809, "steps back"); R.StepFaction(model, 1)
R.ToggleDetailChain(100); eq(R.view.detailChain[100], true); R.ToggleDetailChain(100); eq(R.view.detailChain[100], nil)
model.byId[576] = nil; model.factions = { model.byId[809] }; R.Reconcile(model); eq(R.view.faction, nil, "a missing faction shows the overview")
R.OpenFaction(809); R.ShowOverview(); eq(R.view.faction, nil); eq(R.Settings().lastFaction, nil); eq(R.Back, nil, "no Back step: Escape closes the window")
R.Settings().lastFaction = 12345; R.view.faction = nil; R.Reconcile(model); eq(R.view.faction, nil, "a stale last faction is ignored")
R.Settings().lastFaction = 809; R.Reconcile({ loading = true, factions = {}, byId = {} }); eq(R.view.faction, nil, "loading changes nothing")
R.Reconcile({ notice = "x", factions = {}, byId = {} }); eq(R.view.faction, nil, "a notice changes nothing")
R.Settings().lastFaction = 12345; R.view.faction = nil; R.Reconcile(model); eq(R.Settings().lastFaction, nil, "a stale last faction is cleared")
R.Settings().lastFaction = 809; R.view.faction = nil; R.Reconcile(model); eq(R.view.faction, 809)
model.byId[809].groups = { zones = {}, repeatable = {}, later = {} }; model.byId[809].recs = {}; R.view.selected[809] = 200; R.Reconcile(model)
eq(R.view.selected[809], nil, "empty groups select nothing")
model.byId[809].recs = { [200] = { id = 200 } }; R.Select(809, 200); eq(R.view.selected[809], 200); R.ToggleDetailChain(200); R.ToggleDetailChain(999); R.Reconcile(model)
eq(R.view.detailChain[200], true); eq(R.view.detailChain[999], nil, "gone detail chains are dropped")
R.ShowOverview(); eq(R.view.selected[809], 200, "going back keeps the selection")
do
    local three = { byId = { [1] = FM(1, { 10 }), [2] = FM(2, { 20 }), [3] = FM(3, { 30 }) } }
    three.factions = { three.byId[1], three.byId[2], three.byId[3] }
    R.ShowOverview(); R.StepFaction(three, -1); eq(R.view.faction, 3, "back from the overview is the last faction")
    R.ShowOverview(); R.StepFaction(three, 1); eq(R.view.faction, 1, "forward from the overview is the first faction")
    R.ShowOverview()
end
rawset(R.Settings(), "collapsed", false); eq(R.IsCollapsed("later"), true, "missing collapsed table uses the defaults")
R.SetCollapsed("later", false); eq(R.IsCollapsed("later"), false); eq(R.IsCollapsed("repeatable"), true)
R.Settings().collapsed = {}; eq(R.IsCollapsed("repeatable"), true, "an absent key keeps its default")
ns.ResetFeature("RepFinder"); eq(R.Settings().hideFinished, false, "reset restores defaults"); eq(R.IsCollapsed("later"), true)
end)
for k, v in pairs(saved) do _G[k] = v[1] end
if not good then error(problem, 0) end
