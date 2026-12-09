addon("Features/TurnInRoute/RouteSources.lua")
addon("Features/TurnInRoute/RouteAutoFly.lua")
local AF = assert(ns.RouteAutoFly, "RouteAutoFly loaded")
local Src = ns.RouteSources

local saved = {}
local function Stub(values)
    for k, v in pairs(values) do
        if saved[k] == nil then saved[k] = { rawget(_G, k) } end
        _G[k] = v
    end
end

local CURRENT, REACHABLE, UNREACHABLE = 0, 1, 2
local shift, combat, mapID = false, false, 1414
local nodes, taken, printed = {}, {}, {}
local profile = { autoFly = true }
Stub({
    Enum = { FlightPathState = { Current = CURRENT, Reachable = REACHABLE, Unreachable = UNREACHABLE } },
    IsShiftKeyDown = function() return shift end,
    InCombatLockdown = function() return combat end,
    GetTaxiMapID = function() return mapID end,
    C_TaxiMap = { GetAllTaxiNodes = function(id) return id == mapID and nodes or {} end },
    TakeTaxiNode = function(slot) taken[#taken + 1] = slot end,
})
local savedPrint, savedSettings = ns.Print, ns.GetSettings
ns.Print = function(msg) printed[#printed + 1] = msg end
ns.GetSettings = function(key) eq(key, "TurnInRoute", "reads the Turn-in Route settings"); return profile end

local function Reset()
    shift, combat, mapID = false, false, 1414
    taken, printed = {}, {}
    nodes = {
        { nodeID = 10, slotIndex = 1, name = "Ratchet", state = CURRENT },
        { nodeID = 15, slotIndex = 2, name = "Crossroads", state = REACHABLE },
        { nodeID = 20, slotIndex = 3, name = "Orgrimmar", state = REACHABLE },
    }
end
local function Legs(steps)
    return { { number = 1, stop = { name = "Stop" }, steps = steps } }
end
local function Flight(hops, passed, wasTaken) return { kind = "flight", hops = hops, passed = passed, taken = wasTaken } end
local function Ground() return { kind = "ground" } end

local function Expect(legs, keys, name)
    Reset()
    AF.OnOpened(legs, keys)
    eq(#taken, 0, name .. ": does not fly")
    eq(#printed, 0, name .. ": prints nothing")
end

Reset()
AF.OnOpened(Legs({ Ground(), Flight({ 10, 15, 20 }), Ground() }), nil)
eq(#taken, 1, "flies once")
eq(taken[1], 3, "takes the destination's slot")
eq(printed[1], "Quest Route: flying to Orgrimmar. Hold Shift at a flight master to choose yourself.", "chat line")

profile = { autoFly = false }
Expect(Legs({ Flight({ 10, 20 }) }), nil, "setting off")
profile = { autoFly = true }
Reset()
AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
eq(taken[1], 3, "a profile switch back to the default flies again")

Expect({}, nil, "no route")
do
    Reset()
    shift = true
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "Shift held: does not fly")
    Reset()
    combat = true
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "in combat: does not fly")
end
Expect(Legs({ Ground(), { kind = "entrance", passed = false } }), nil, "next travel step is an entrance")
Expect(Legs({ Ground() }), nil, "leg without travel")
Expect({ { steps = { Flight({ 10, 20 }) }, done = true }, { steps = { Ground() } } }, nil, "flight only in a done leg")
Expect({ { steps = { Ground() } }, { steps = { Flight({ 10, 20 }) } } }, nil, "flight only in a later leg")
Expect(Legs({ Flight({ 15, 20 }) }), nil, "flight starts at another node")
Expect(Legs({ Flight({ 10, 99 }) }), nil, "destination not listed")
do
    Reset()
    nodes[3].state = UNREACHABLE
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "unreachable destination: does not fly")
    Reset()
    nodes[1].state = REACHABLE
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "no current node: does not fly")
    Reset()
    mapID = nil
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "no taxi map: does not fly")
end

Reset()
AF.OnOpened(Legs({ Flight({ 10, 15 }, true, true), Ground(), Flight({ 10, 20 }) }), nil)
eq(taken[1], 3, "a taken flight is skipped for the next one")
Reset()
AF.OnOpened(Legs({ Flight({ 10, 20 }, true) }), nil)
eq(taken[1], 3, "a flight passed by reaching its flight point still flies")
Reset()
AF.OnOpened(Legs({ { kind = "boat", from = { name = "Menethil" } }, Ground(), Flight({ 10, 20 }) }), nil)
eq(taken[1], 3, "a boat not marked passed before the flight does not block it")
Reset()
AF.OnOpened(Legs({ { kind = "entrance", passed = false }, Flight({ 10, 20 }) }), nil)
eq(taken[1], 3, "an unpassed entrance before the flight does not block it")
do
    local first = { number = 1, steps = { Flight({ 10, 15 }) } }
    local second = { number = 2, steps = { Flight({ 10, 20 }) } }
    Reset()
    AF.OnOpened({ first, second }, nil, second)
    eq(taken[1], 3, "the leg the arrow points at decides the flight")
    Reset()
    AF.OnOpened({ first, second }, nil, nil)
    eq(taken[1], 2, "without an arrowed leg the first open leg decides")
    Reset()
    second.done = true
    AF.OnOpened({ first, second }, nil, second)
    eq(taken[1], 2, "a done arrowed leg falls back to the first open leg")
end
Reset()
AF.OnOpened(Legs({ { kind = "teleport" }, Ground(), Flight({ 10, 20 }) }), nil)
eq(taken[1], 3, "a teleport before the flight is not a travel step to pass")

Src.Register("books-test", { title = "Books", hidden = true, windowTitle = "Book Route", collect = function() return {}, 0 end })
Reset()
AF.OnOpened(Legs({ Flight({ 10, 20 }) }), { "books-test" })
eq(printed[1], "Book Route: flying to Orgrimmar. Hold Shift at a flight master to choose yourself.", "book route title")

do
    local secret = {}
    Stub({ issecretvalue = function(v) return v == secret end })
    Reset()
    nodes[3].slotIndex = secret
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "secret slot: does not fly")
    Reset()
    nodes[1].nodeID = secret
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "secret current node: does not fly")
    Reset()
    nodes[3].name = secret
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(taken[1], 3, "secret name still flies")
    eq(printed[1], "Quest Route: flying to your destination. Hold Shift at a flight master to choose yourself.", "secret name falls back")
    shift = secret
    taken = {}
    AF.OnOpened(Legs({ Flight({ 10, 20 }) }), nil)
    eq(#taken, 0, "secret Shift state: does not fly")
end

ns.Print, ns.GetSettings = savedPrint, savedSettings
for k, v in pairs(saved) do _G[k] = v[1] end
