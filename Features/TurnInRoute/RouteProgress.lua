local _, ns = ...
local RP = ns.RoutePlanner
local Plain = ns.Plain

local function Legs()
    local St = ns.RouteState
    return St and St.legs
end

local function Compute()
    local legs = Legs()
    if not legs or #legs == 0 then return nil end
    local p = { total = 0, left = 0, seconds = 0, allSeconds = 0, flights = 0, boats = 0 }
    local first
    local open = {}
    for i, leg in ipairs(legs) do
        p.total = math.max(p.total, Plain.Number(leg.number) or i)
        local time = Plain.Number(leg.time)
        p.allSeconds = p.allSeconds and time and p.allSeconds + time or nil
        if not leg.done then
            p.left = p.left + 1
            first = first or leg
            open[leg] = true
            p.seconds = p.seconds and time and p.seconds + time or nil
            for _, step in ipairs(leg.steps or {}) do
                if not step.passed then
                    if step.kind == "flight" then p.flights = p.flights + 1
                    elseif step.kind == "boat" then p.boats = p.boats + 1 end
                end
            end
        end
    end
    p.total = math.max(p.total, #legs)
    p.done = p.total - p.left
    local W = ns.RouteWaypoints
    local arrow = W and W.ArrowLeg()
    p.current = arrow and open[arrow] and arrow or first
    p.index = p.current and (Plain.Number(p.current.number) or p.done + 1)
    return p
end

function RP.Progress()
    local Hub = ns.Hub
    if not (Hub and Hub.Memo) then return Compute() end
    return Hub.Memo("route.progress", function() return Compute() or false end) or nil
end

local NO_ROUTE = "Plan one on Route"

function RP.HubCell()
    local p = RP.Progress()
    if not (p and p.current) then
        local Mix = ns.RouteMix
        return { title = "Route stop", value = "No route", valueColor = "grey", section = "route", detail2 = NO_ROUTE,
            tip = Mix and Mix.LastMessage() }
    end
    local cell = { title = "Route stop", section = "route", cur = p.done, max = p.total }
    cell.value = (p.index or p.done + 1) .. " of " .. p.total
    if p.seconds then
        cell.detail = ns.UI.Minutes(math.max(1, math.ceil(p.seconds / 60))) .. " left"
    else
        cell.detail = p.left == 1 and "1 stop left" or ns.UI.FormatNumber(p.left) .. " stops left"
    end
    local name = p.current.stop and Plain.Text(p.current.stop.name)
    if name then cell.detail2 = "Next: " .. name end
    return cell
end
