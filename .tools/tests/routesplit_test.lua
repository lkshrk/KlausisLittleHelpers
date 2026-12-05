local files = assert(loadfile(".tools/tests/routefiles.lua"))()
for _, path in ipairs(files) do
    local n = 0
    for _ in io.lines(path) do n = n + 1 end
    ok(n <= 400, path .. " has " .. n .. " lines")
end
for _, f in ipairs(files) do addon(f) end
local RP = ns.RoutePlanner
for _, name in ipairs({ "RegisterSource", "Sources", "Collect", "MergeStops", "WaypointSteps", "PlanSources",
    "UsingShortestPath", "SettingsChanged", "Plan", "TravelTimes", "RestoreKeep", "Start", "Restore", "Abort",
    "Ready", "Active", "Init" }) do
    eq(type(RP[name]), "function", "RP." .. name)
end
eq(RP.MergeStops, ns.RouteSources.Merge); eq(RP.Plan, ns.RouteTravel.Plan)
