assert(setfenv(assert(loadfile(".tools/tests/routeevents_fixture.lua")), getfenv(1)))()
local RP = ns.RoutePlanner
TargetChanged(nil)
instanceID = 429
Stub({ GetInstanceInfo = function() return "Dire Maul", "party", 1, "", 5, 0, false, instanceID end })

local function Kinds(plan)
    local kinds = {}
    for _, step in ipairs(plan.route[1].steps) do kinds[#kinds + 1] = step.kind end
    return table.concat(kinds, ",")
end
local function Far() return { { name = "Far", mapID = 1, x = 10, y = 0, quests = { "Q" }, questIds = { 1 } } } end
local plan = RP.Plan(Far(), {})
eq(Kinds(plan), "ground,flight,ground", "two taxi nodes: walk to A, fly to B, walk on")
eq(table.concat(plan.route[1].steps[2].hops, ","), "10,20")
faction[20] = 0
eq(Kinds(RP.Plan(Far(), {})), "ground", "Horde-only node excluded for Alliance")
faction[20] = 1
eq(Kinds(RP.Plan(Far(), {})), "ground,flight,ground", "Alliance node allowed for Alliance")
faction[20] = 2

local times = RP.TravelTimes({ { mapID = 1, x = 0, y = 7 }, { x = 1, y = 1 }, { mapID = 1, x = 10, y = 0 } }, {})
eq(#times, 3, "one time per point")
eq(times[2], math.huge, "a point without a map is unknown")
ok(times[3] < times[1], "the far point a flight reaches comes before the nearer one on foot")
ok(math.abs(times[1] - 7000 * 1.3 / 7) < 1, "ground time on the detoured straight line")
local savedPosition = hbd.GetPlayerWorldPosition
hbd.GetPlayerWorldPosition = function() end
eq(RP.TravelTimes({ { mapID = 1, x = 0, y = 7 } }, {}), nil, "no player position, no times")
hbd.GetPlayerWorldPosition = savedPosition
eq(RP.TravelTimes({}, {})[1], nil, "no points, empty times")
local function Fly(seconds, landX)
    charStore = {}
    onTaxi = true
    hooks.TakeTaxiNode(2)
    onTaxi = false
    now = now + seconds
    player.wx, player.wy = landX, 0
    Fire("PLAYER_CONTROL_GAINED")
    return charStore.turnInRoute and charStore.turnInRoute.taxiSpeed
end
ok(math.abs((Fly(9980 / 40, 9990) or 0) - 40) < 1e-9, "40 yd/s at the destination is learned")
eq(Fly(9980 / 100, 9990), nil, "100 yd/s is above the clamp")
eq(Fly(9980 / 10, 9990), nil, "10 yd/s is below the clamp")
eq(Fly(9980 / 40, 5000), nil, "landing away from the destination is ignored")
ok(math.abs((Fly(9980 / 40, 9990 + 60) or 0) - 40) < 1e-9, "landing within the radius counts")

charStore = {}
local function Mount(speed, taxi)
    mounted, runSpeed, onTaxi = true, speed, taxi == true
    Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    RunTimers()
    onTaxi = false
    return charStore.turnInRoute.mountSpeed
end
eq(Mount(14), 14)
eq(Mount(30), 30, "a sprint raises the speed for now")
for _ = 1, 4 do Mount(14) end
eq(Mount(14), 14, "and ages out after five samples")
eq(Mount(60, true), 14, "taxi speed is not a mount sample")
mounted, runSpeed = false, 50
Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
RunTimers()
eq(charStore.turnInRoute.mountSpeed, 14, "not mounted, no sample")

RP.Abort()
local inside = Leg("Lorekeeper Lydros", 5, { 77 })
inside.steps = {}
inside.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
eq(RP.Start({ start = Point("start", "Start", 0, 0), route = { inside } }, { waypoints = "add" }), 2, "entrance and giver waypoints")
local leg = entries[1].leg
eq(leg.steps[#leg.steps].kind, "entrance"); eq(leg.transit[1].uid.title, "1. Enter via Dire Maul entrance")
eq(arrows[#arrows], leg.transit[1].uid, "arrow points at the entrance first")
ok(entries[1].steps[1].text == "Enter via Dire Maul entrance", "route list names the entrance")
eq(charStore.turnInRoute.route.legs[1].steps[#leg.steps].kind, "entrance", "saved route keeps the entrance")
TomTom:RemoveWaypoint(leg.transit[1].uid); RunTimers()
eq(leg.steps[#leg.steps].passed, true); eq(arrows[#arrows], leg.uid, "then the giver")
Stub({ IsInInstance = function() return true, "party" end })
Fire("PLAYER_ENTERING_WORLD")
Stub({ IsInInstance = function() return false, "none" end })
Fire("PLAYER_ENTERING_WORLD")
eq(leg.steps[#leg.steps].passed, true, "an entrance passed by arrival stays passed on leaving the instance")
eq(leg.transit[1] and leg.transit[1].uid, nil, "and gets no waypoint again")
eq(arrows[#arrows], leg.uid, "the arrow stays on the giver")
eq(charStore.turnInRoute.route.legs[1].steps[#leg.steps].passed, true, "the saved route keeps it passed")
RP.Abort()
local world = hbd.GetWorldCoordinatesFromZone
hbd.GetWorldCoordinatesFromZone = function(_, x, y, mapID) if mapID == 1444 then return x * 1000, y * 1000, 0 end end
local instancePlan = RP.Plan({ { name = "Lorekeeper Lydros", mapID = 236, x = 0.5, y = 0.5, quests = { "Libram" }, questIds = { 77 },
    entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" } } }, {})
eq(instancePlan.unknown, 0, "an instance giver is located by its entrance"); eq(#instancePlan.route, 1); eq(instancePlan.route[1].stop.wx, 590)
hbd.GetWorldCoordinatesFromZone = world

RP.Abort()
local own = Leg("Ordinary", 5, { 81 })
own.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Somewhere" }
local ownPlan = RP.Plan({ { name = "Ordinary", mapID = 1, x = 0.5, y = 0.5, quests = { "Q" }, questIds = { 81 }, entrance = own.stop.entrance } }, {})
eq(ownPlan.route[1].stop.wx, 500, "a stop with its own coordinates keeps its own location")

local function Guarded(entrance)
    RP.Abort()
    local g = Leg("Guarded", 5, { 82 })
    g.steps = {}
    g.stop.entrance = entrance
    RP.Start({ start = Point("start", "Start", 0, 0), route = { g } }, { waypoints = "add" })
    return entries[1].leg
end
eq(#Guarded({ x = 0.1, y = 0.1, name = "No map" }).steps, 0, "an entrance without a map adds no step")
eq(#Guarded({ mapID = 1444, x = 0.1, y = 0.1 }).steps, 0, "an entrance without a name adds no step")

local function SavedEntranceRoute()
    RP.Abort()
    local g = Leg("Lydros", 5, { 83 })
    g.steps = {}
    g.stop.entrance = { mapID = 1444, x = 0.59, y = 0.45, name = "Dire Maul entrance" }
    RP.Start({ start = Point("start", "Start", 0, 0), route = { g } }, { waypoints = "add" })
    return entries[1].leg
end
local fresh = SavedEntranceRoute()
local unpassedSave = CopyTable(charStore.turnInRoute.route)
TomTom:RemoveWaypoint(fresh.transit[1].uid); RunTimers()
local passedSave = CopyTable(charStore.turnInRoute.route)
eq(passedSave.legs[1].steps[1].passed, true, "passed entrance is saved as passed")

RP.Abort()
charStore.turnInRoute.route = CopyTable(unpassedSave)
RP.Restore()
local restoredLeg = entries[1].leg
eq(#restoredLeg.transit, 1, "restore adds the waypoint of an unpassed entrance")
eq(restoredLeg.transit[1].uid.title, "1. Enter via Dire Maul entrance")
eq(restoredLeg.stop.entrance and restoredLeg.stop.entrance.name, "Dire Maul entrance", "restore keeps the stop's entrance")

RP.Abort()
charStore.turnInRoute.route = CopyTable(passedSave)
RP.Restore()
restoredLeg = entries[1].leg
eq(#restoredLeg.transit, 0, "restore skips the waypoint of a passed entrance")
eq(restoredLeg.steps[1].passed, true)

RP.Abort()
passedSave.shortestPath = true
charStore.turnInRoute.route = CopyTable(passedSave)
RP.Restore()
local replanned = entries[1].leg
local entranceSteps = 0
for _, step in ipairs(replanned.steps) do if step.kind == "entrance" then entranceSteps = entranceSteps + 1 end end
eq(entranceSteps, 1, "a legacy Shortest Path save keeps one entrance step")
eq(replanned.steps[#replanned.steps].passed, true, "and keeps the entrance passed")
eq(#replanned.transit, 0, "and adds no waypoint for the passed entrance")
RP.Abort()

Stub({ IsInInstance = function() return true, "party" end })
eq(DireMaul(429).steps[1].passed, true)
local enteredSave = CopyTable(charStore.turnInRoute.route)
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })
charStore.turnInRoute.route = CopyTable(enteredSave)
RP.Restore()
restoredLeg = entries[1].leg
eq(restoredLeg.steps[1].passed, false, "restore outside the instance re-arms an entrance passed by entering it")
eq(#restoredLeg.transit, 1, "and adds its waypoint again")
eq(arrows[#arrows], restoredLeg.transit[1] and restoredLeg.transit[1].uid, "the arrow points at the entrance")
eq(charStore.turnInRoute.route.legs[1].steps[1].passed, false, "the saved route keeps it re-armed")
RP.Abort()
Stub({ IsInInstance = function() return true, "party" end })
charStore.turnInRoute.route = CopyTable(enteredSave)
shown = false
RP.Restore()
eq(entries[1].leg.steps[1].passed, true, "restore inside the instance keeps it passed")
eq(shown, true, "a restore shows the window")
ok(PauseShown(), "a route restored inside an instance is paused")
RP.Abort()
Stub({ IsInInstance = function() return false, "none" end })

ok(watchedEvents.TAXIMAP_OPENED, "the planner watches the flight map");
(function()
    local function AutoFlyPasses(flown)
        local at = 10
        local function TaxiNodes()
            local list = {}
            for i, id in ipairs({ 10, 20, 30 }) do list[i] = { slotIndex = i, nodeID = id, name = "N" .. id, state = id == at and 0 or 1 } end
            return list
        end
        Stub({ C_TaxiMap = { GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap, GetAllTaxiNodes = TaxiNodes } })
        local function TwoFlights()
            local flightLeg = Leg("Far", 9.5, { 1 })
            flightLeg.steps = {
                { kind = "flight", from = Point("taxi", "N10", 0.01, 0), to = Point("taxi", "N20", 5, 0), hops = { 10, 20 } },
                { kind = "flight", from = Point("taxi", "N20", 5.01, 0), to = Point("taxi", "N30", 9, 0), hops = { 20, 30 } },
            }
            return { start = Point("start", "Start", 0, 0), route = { flightLeg } }
        end
        local function TakeOff(dest)
            Fire("TAXIMAP_OPENED")
            local slot = flown[#flown]
            hooks.TakeTaxiNode(slot)
            onTaxi = true
            Fire("PLAYER_CONTROL_LOST"); RunTimers()
            onTaxi, at = false, dest
            return slot
        end

        local savedTomTom = _G.TomTom
        _G.TomTom = nil
        at = 10
        RP.Start(TwoFlights(), {})
        local steps = entries[1].leg.steps
        eq(TakeOff(20), 2, "without TomTom the first flight is taken")
        eq(steps[1].passed, true, "taking off to a flight step's destination marks it passed")
        eq(steps[2].passed, nil, "and only that step")
        eq(TakeOff(30), 3, "the second flight in the same flightLeg is taken too")
        eq(steps[2].passed, true, "and marked passed on takeoff")
        eq(charStore.turnInRoute.route.legs[1].steps[2].passed, true, "the saved route keeps it passed")
        RP.Abort()
        _G.TomTom = savedTomTom

        at = 10
        RP.Start(TwoFlights(), { waypoints = "add" })
        local flightLeg = entries[1].leg
        eq(#flightLeg.transit, 2, "with TomTom both flights get transit waypoints")
        local firstUid, secondUid = flightLeg.transit[1].uid, flightLeg.transit[2].uid
        TakeOff(20)
        eq(flightLeg.steps[1].passed, true, "with TomTom the flight taken is passed")
        eq(flightLeg.steps[2].passed, nil, "the next flight is not marked as well")
        eq(valid[firstUid], nil, "the flight's own waypoint is removed"); eq(valid[secondUid], true, "the next flight keeps its waypoint")
        TakeOff(30)
        eq(flightLeg.steps[2].passed, true, "the second flight passes on its own takeoff")
        RP.Abort()

        at = 10
        RP.Start(TwoFlights(), { waypoints = "add" })
        flightLeg = entries[1].leg
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(flightLeg.steps[1].passed, true, "a taxi without a known destination still passes the first flight waypoint")
        eq(flightLeg.steps[2].passed, nil)
        RP.Abort()
    end

    local function AutoFlyFindings(flown)
        local at = 10
        Stub({ C_TaxiMap = { GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap, GetAllTaxiNodes = function()
            local list = {}
            for i, id in ipairs({ 10, 20, 30, 40 }) do list[i] = { slotIndex = i, nodeID = id, name = "N" .. id, state = id == at and 0 or 1, position = { x = i * 0.1, y = 0 } } end
            return list
        end } })
        local function Flight(id, from, to, hops)
            return { kind = "flight", from = Point("taxi", from, id * 0.01, 0), to = Point("taxi", to, id * 0.1, 0), hops = hops }
        end
        local function Route(...)
            local route = {}
            for i, steps in ipairs({ ... }) do
                route[i] = Leg("Stop" .. i, 9 + i * 0.1, { i })
                route[i].steps = steps
            end
            return { start = Point("start", "Start", 0, 0), route = route }
        end
        local function Open()
            local count = #flown
            Fire("TAXIMAP_OPENED")
            return flown[count + 1]
        end
        local function TakeOff(slot, dest)
            hooks.TakeTaxiNode(slot)
            onTaxi = true
            Fire("PLAYER_CONTROL_LOST"); RunTimers()
            onTaxi, at = false, dest
        end

        local savedDefault, savedAdd = TomTom.DefaultCallbacks, TomTom.AddWaypoint
        local reached = {}
        TomTom.DefaultCallbacks = function()
            return { distance = { [10] = function(_, uid) TomTom:RemoveWaypoint(uid) end } }
        end
        TomTom.AddWaypoint = function(self, mapID, x, y, opts)
            local uid = savedAdd(self, mapID, x, y, opts)
            reached[uid] = opts.callbacks.distance[10]
            return uid
        end
        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }), { waypoints = "add" })
        local flightLeg = entries[1].leg
        local transit = flightLeg.transit[1].uid
        reached[transit]("distance", transit); RunTimers()
        eq(flightLeg.steps[1].passed, true, "reaching the flight point clears its waypoint and passes the step")
        eq(Open(), 2, "auto-fly still flies at the flight master after the arrival clear")
        TakeOff(2, 20)
        eq(flightLeg.steps[1].taken, true, "taking that flight marks it taken")
        eq(Open(), nil, "a taken flight does not fly again")
        RP.Abort()
        TomTom.DefaultCallbacks, TomTom.AddWaypoint = savedDefault, savedAdd

        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }), { kind = "ground", from = Point("taxi", "N20", 0.1, 0), to = Point("taxi", "N30", 0.3, 0) }, Flight(3, "N30", "N40", { 30, 40 }) }), { waypoints = "add" })
        flightLeg = entries[1].leg
        TakeOff(2, 20)
        eq(flightLeg.steps[1].taken, true, "the first flight of an A-B, walk, C-D leg is taken")
        TakeOff(1, 10)
        eq(flightLeg.steps[3].passed, nil, "a taxi to a node no flight goes to passes nothing")
        eq(flightLeg.steps[3].taken, nil, "and takes nothing")
        RP.Abort()

        local savedTomTom = _G.TomTom
        _G.TomTom = nil
        at = 10
        RP.Start(Route({ { kind = "boat", from = Point("dock", "Menethil", 0.02, 0), to = Point("dock", "Theramore", 0.03, 0) },
            Flight(1, "N10", "N20", { 10, 20 }) }), {})
        eq(Open(), 2, "boat Menethil-Theramore, then fly Theramore-Gadgetzan without TomTom flies")
        RP.Abort()

        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }), {})
        hooks.TakeTaxiNode(2)
        for _ = 1, 21 do RunTimers() end
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a scripted taxi after a given-up takeoff takes nothing")
        RP.Abort()
        RP.Start(Route({ Flight(1, "N10", "N30", { 10, 30 }) }), {})
        hooks.TakeTaxiNode(3)
        now = now + 11
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a scripted taxi long after an untimed TakeTaxiNode takes nothing")
        RP.Abort()
        hooks.TakeTaxiNode(3)
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        RP.Start(Route({ Flight(1, "N10", "N30", { 10, 30 }) }), {})
        onTaxi = true; Fire("PLAYER_CONTROL_LOST"); RunTimers(); onTaxi = false
        eq(entries[1].leg.steps[1].passed, nil, "a taxi taken with no route leaves no target for a later one")
        RP.Abort()
        _G.TomTom = savedTomTom

        at = 10
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }, { Flight(2, "N10", "N30", { 10, 30 }) }), { waypoints = "add" })
        eq(Open(), 2, "without a picked stop the first open leg's flight flies")
        RP.Abort()
        RP.Start(Route({ Flight(1, "N10", "N20", { 10, 20 }) }, { Flight(2, "N10", "N30", { 10, 30 }) }), { waypoints = "add" })
        winOpts.onArrow(entries[2].leg)
        eq(Open(), 3, "a picked stop's leg decides the flight")
        TakeOff(3, 30)
        eq(entries[2].leg.steps[1].taken, true, "the takeoff marks the picked leg's flight")
        eq(entries[1].leg.steps[1].taken, nil, "not the first leg's")
        RP.Abort()
    end

    local flown = {}
    Stub({
        Enum = { FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 } },
        IsShiftKeyDown = function() return false end,
        InCombatLockdown = function() return false end,
        TakeTaxiNode = function(slot) flown[#flown + 1] = slot end,
        C_TaxiMap = {
            GetTaxiNodesForMap = C_TaxiMap.GetTaxiNodesForMap,
            GetAllTaxiNodes = function()
                return { { slotIndex = 1, nodeID = 10, name = "A", state = 0 }, { slotIndex = 2, nodeID = 20, name = "B", state = 1 } }
            end,
        },
    })
    ns.GetSettings = function() return { autoFly = true } end
    Fire("TAXIMAP_OPENED")
    eq(#flown, 0, "no route: the flight map opens as usual")
    RP.Start(TwoLegs(), {})
    local printedBefore = #printed
    Fire("TAXIMAP_OPENED")
    eq(flown[1], 2, "an active route flies to its next flight destination")
    eq(printed[printedBefore + 1], "Quest Route: flying to B. Hold Shift at a flight master to choose yourself.", "and says so")
    ok(hooks.TakeTaxiNode == ns.RouteTravel.OnTakeTaxiNode, "flight timing still hooks TakeTaxiNode")
    RP.Abort()
    AutoFlyPasses(flown)
    AutoFlyFindings(flown)
end)()
Cleanup()
