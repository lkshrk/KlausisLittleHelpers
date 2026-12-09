local _, ns = ...

local AF = {}
ns.RouteAutoFly = AF

local KEY = "TurnInRoute"
local Plain = ns.Plain

local function State(name, fallback)
    local states = Enum and Enum.FlightPathState
    return states and states[name] or fallback
end

function AF.Leg(legs, arrowLeg)
    if arrowLeg and not arrowLeg.done then return arrowLeg end
    for _, leg in ipairs(legs) do
        if not leg.done then return leg end
    end
end

function AF.NextFlight(legs, current, arrowLeg)
    local leg = AF.Leg(legs, arrowLeg)
    for _, step in ipairs(leg and leg.steps or {}) do
        local hops = step.hops
        if step.kind == "flight" and not step.taken and type(hops) == "table" and #hops >= 2 and hops[1] == current then
            return step
        end
    end
end

local function Read(nodes, target)
    local current, node
    for _, n in ipairs(nodes) do
        local id = Plain.Number(n.nodeID)
        if id and Plain.Number(n.state) == State("Current", 0) then current = id end
        if id and target and id == target then node = n end
    end
    return current, node
end

function AF.Destination(step, nodes)
    local hops = step.hops
    local current, target = Read(nodes, hops[#hops])
    if current ~= hops[1] or not target then return nil end
    if Plain.Number(target.state) ~= State("Reachable", 1) then return nil end
    local slot = Plain.Number(target.slotIndex)
    if not slot then return nil end
    return slot, Plain.Text(target.name)
end

local function Held(value)
    return Plain.IsSecret(value) or value == true
end

function AF.OnOpened(legs, keys, arrowLeg)
    if ns.GetSettings(KEY).autoFly == false then return end
    if Held(IsShiftKeyDown()) or Held(InCombatLockdown()) then return end
    local mapID = Plain.Number(GetTaxiMapID())
    if not mapID then return end
    local nodes = C_TaxiMap.GetAllTaxiNodes(mapID) or {}
    local step = AF.NextFlight(legs, (Read(nodes)), arrowLeg)
    if not step then return end
    local slot, name = AF.Destination(step, nodes)
    if not slot then return end
    TakeTaxiNode(slot)
    local title = ns.RouteSources.Words(keys).windowTitle
    ns.Print(title .. ": flying to " .. (name or "your destination") .. ". Hold Shift at a flight master to choose yourself.")
end
