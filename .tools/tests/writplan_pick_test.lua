addon("Core/UI.lua")
ns.RegisterFeature = function() end
ns.GetSettings = function() return {} end
ns.WritState = {
    Snapshot = function() return { prices = {}, owned = {}, doneToday = {}, data = {} } end,
    BuildCandidates = function() return { writs = {}, crates = {}, unpriced = {} } end,
    Standing = function() return { standingID = 5 } end,
}
ns.WritSearch = { FavorPlan = function() return { lines = {}, cost = 0, gain = 0, short = 0 } end }
for _, n in ipairs({ "Core", "Options", "Price", "Rows", "Text" }) do addon("Features/WritCrate/WritPlan" .. n .. ".lua") end
local P = ns.WritPlanner

local r = P.Calculate(nil, nil, "favor", "500", 0)
eq(r.target, 500)
eq(r.selected, 1, "the picked level selects its option")
eq(r.view and r.view.option, r.options[1], "the picked option gets a view")
eq(r.plan, r.options[1].plan)

r = P.Calculate(nil, nil, "favor", "500")
eq(r.selected, nil, "no pick selects nothing")
eq(r.view, nil)
eq(r.plan, r.options[1].plan, "the first option stays the plan")

r = P.Calculate(nil, nil, "favor", "500", 0.5)
eq(r.selected, nil, "a pick that matches no level selects nothing")
